terraform {
  required_version = ">= 1.6.0, < 2.0.0"

  required_providers {
    yandex = {
      source  = "yandex-cloud/yandex"
      version = "= 0.215.0"
    }
  }
}

# YC_TOKEN, YC_CLOUD_ID and YC_FOLDER_ID are supplied by the execution
# environment. Credentials and account identifiers are deliberately absent
# from terraform.tfvars and from Terraform outputs.
provider "yandex" {
  zone = var.default_zone
}

locals {
  common_labels = {
    project     = var.project_name
    environment = var.environment
    managed_by  = "terraform"
    data_class  = "non-clinical"
  }

  nodes = {
    for zone, cidr in var.app_subnets : zone => {
      cidr   = cidr
      suffix = trimprefix(zone, "ru-central1-")
    }
  }

  subnet_zones = sort(keys(var.app_subnets))
}

check "default_zone_is_configured" {
  assert {
    condition     = contains(keys(var.app_subnets), var.default_zone)
    error_message = "default_zone must be one of the zones declared in app_subnets."
  }
}

check "app_subnets_do_not_overlap" {
  assert {
    condition = alltrue(flatten([
      for left_index, left_zone in local.subnet_zones : [
        for right_index, right_zone in local.subnet_zones :
        left_index >= right_index ? true : !try(
          cidrhost("${cidrhost(var.app_subnets[right_zone], 0)}/${split("/", var.app_subnets[left_zone])[1]}", 0) == cidrhost(var.app_subnets[left_zone], 0) ||
          cidrhost("${cidrhost(var.app_subnets[left_zone], 0)}/${split("/", var.app_subnets[right_zone])[1]}", 0) == cidrhost(var.app_subnets[right_zone], 0),
          false
        )
      ]
    ]))
    error_message = "app_subnets CIDR ranges must not overlap."
  }
}

check "vm_shape_is_supported" {
  assert {
    condition = (
      contains([20, 50], var.vm_core_fraction) &&
      contains([2, 4], var.vm_cores) &&
      contains([0.5, 1, 1.5, 2, 2.5, 3, 3.5, 4], var.vm_memory_gb / var.vm_cores)
      ) || (
      var.vm_core_fraction == 100 &&
      contains([2, 4, 6, 8], var.vm_cores) &&
      var.vm_memory_gb / var.vm_cores >= 1 &&
      var.vm_memory_gb / var.vm_cores <= 16 &&
      floor(var.vm_memory_gb / var.vm_cores) == var.vm_memory_gb / var.vm_cores
    )
    error_message = "The vCPU, RAM and core-fraction combination is not supported by standard-v3."
  }
}

data "yandex_compute_image" "ubuntu" {
  family = var.image_family
}

resource "yandex_vpc_network" "portal" {
  name        = "${var.project_name}-vpc"
  description = "Non-clinical self-service portal lab network"
  labels      = local.common_labels
}

resource "yandex_vpc_gateway" "egress" {
  name        = "${var.project_name}-nat"
  description = "Outbound-only managed NAT gateway for private portal nodes"
  labels      = local.common_labels

  shared_egress_gateway {}
}

resource "yandex_vpc_route_table" "egress" {
  name       = "${var.project_name}-egress"
  network_id = yandex_vpc_network.portal.id
  labels     = local.common_labels

  static_route {
    destination_prefix = "0.0.0.0/0"
    gateway_id         = yandex_vpc_gateway.egress.id
  }
}

resource "yandex_vpc_subnet" "app" {
  for_each = local.nodes

  name           = "${var.project_name}-app-${each.value.suffix}"
  description    = "Private application subnet in ${each.key}"
  zone           = each.key
  network_id     = yandex_vpc_network.portal.id
  route_table_id = yandex_vpc_route_table.egress.id
  v4_cidr_blocks = [each.value.cidr]
  labels         = merge(local.common_labels, { zone = each.value.suffix })
}

resource "yandex_vpc_security_group" "portal_nodes" {
  name        = "${var.project_name}-portal-nodes"
  description = "Only portal traffic and NLB health checks; no SSH ingress"
  network_id  = yandex_vpc_network.portal.id
  labels      = local.common_labels

  ingress {
    description    = "Portal traffic forwarded by the external NLB"
    protocol       = "TCP"
    port           = var.application_port
    v4_cidr_blocks = var.allowed_ingress_cidrs
  }

  ingress {
    description       = "Health checks from Yandex Network Load Balancer"
    protocol          = "TCP"
    port              = var.application_port
    predefined_target = "loadbalancer_healthchecks"
  }

  egress {
    description    = "Outbound updates and telemetry through the managed NAT"
    protocol       = "ANY"
    v4_cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "yandex_compute_disk" "portal_data" {
  for_each = local.nodes

  name        = "${var.project_name}-data-${each.value.suffix}"
  description = "Local cache and telemetry buffer; never a source of truth"
  zone        = each.key
  type        = var.data_disk_type
  size        = var.data_disk_size_gb
  labels      = merge(local.common_labels, { zone = each.value.suffix })
}

resource "yandex_compute_instance" "portal" {
  for_each = local.nodes

  name                      = "${var.project_name}-portal-${each.value.suffix}"
  hostname                  = "portal-${each.value.suffix}"
  description               = "Stateless non-clinical self-service portal node"
  platform_id               = var.vm_platform_id
  zone                      = each.key
  allow_stopping_for_update = true
  labels                    = merge(local.common_labels, { zone = each.value.suffix })

  resources {
    cores         = var.vm_cores
    memory        = var.vm_memory_gb
    core_fraction = var.vm_core_fraction
  }

  boot_disk {
    auto_delete = true
    device_name = "boot"

    initialize_params {
      name     = "${var.project_name}-boot-${each.value.suffix}"
      image_id = data.yandex_compute_image.ubuntu.id
      type     = var.boot_disk_type
      size     = var.boot_disk_size_gb
    }
  }

  secondary_disk {
    disk_id     = yandex_compute_disk.portal_data[each.key].id
    device_name = "data"
    auto_delete = false
  }

  network_interface {
    subnet_id          = yandex_vpc_subnet.app[each.key].id
    nat                = false
    security_group_ids = [yandex_vpc_security_group.portal_nodes.id]
  }

  metadata = {
    serial-port-enable = "1"
    user-data = "#cloud-config\n${yamlencode({
      package_update = true
      packages       = ["nginx"]
      write_files = [
        {
          path        = "/var/www/html/index.html"
          permissions = "0644"
          content     = "Future 2.0 non-clinical portal node ${each.value.suffix}\n"
        },
        {
          path        = "/var/www/html/healthz"
          permissions = "0644"
          content     = "ok\n"
        }
      ]
      runcmd = [
        ["bash", "-lc", "set -e; device=/dev/disk/by-id/virtio-data; mkdir -p /srv/portal; if ! blkid $device; then mkfs.ext4 -F $device; fi; grep -q ' /srv/portal ' /etc/fstab || echo \"$device /srv/portal ext4 defaults,nofail 0 2\" >> /etc/fstab; mount -a"],
        ["systemctl", "enable", "--now", "nginx"]
      ]
    })}"
  }

  scheduling_policy {
    preemptible = var.preemptible
  }

  lifecycle {
    ignore_changes = [boot_disk[0].initialize_params[0].image_id]

    precondition {
      condition     = var.boot_disk_size_gb >= data.yandex_compute_image.ubuntu.min_disk_size
      error_message = "boot_disk_size_gb is smaller than the selected image minimum."
    }
  }
}

resource "yandex_lb_target_group" "portal" {
  for_each = local.nodes

  name        = "${var.project_name}-portal-${each.value.suffix}"
  description = "Private portal node in ${each.key}; one target group per subnet and zone"
  region_id   = var.region_id

  target {
    subnet_id = yandex_vpc_subnet.app[each.key].id
    address   = yandex_compute_instance.portal[each.key].network_interface[0].ip_address
  }
}

resource "yandex_lb_network_load_balancer" "portal" {
  name                = "${var.project_name}-portal"
  description         = "External entry point for the non-clinical lab portal"
  region_id           = var.region_id
  type                = "external"
  deletion_protection = var.deletion_protection
  labels              = local.common_labels

  listener {
    name        = "portal-http"
    port        = var.listener_port
    target_port = var.application_port
    protocol    = "tcp"

    external_address_spec {
      ip_version = "ipv4"
    }
  }

  dynamic "attached_target_group" {
    for_each = yandex_lb_target_group.portal

    content {
      target_group_id = attached_target_group.value.id

      healthcheck {
        name                = "portal-health-${local.nodes[attached_target_group.key].suffix}"
        interval            = 5
        timeout             = 2
        unhealthy_threshold = 2
        healthy_threshold   = 2

        http_options {
          port = var.application_port
          path = "/healthz"
        }
      }
    }
  }
}
