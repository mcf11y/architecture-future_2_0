project_name = "future20"
environment  = "lab"
region_id    = "ru-central1"
default_zone = "ru-central1-a"

app_subnets = {
  ru-central1-a = "10.40.10.0/24"
  ru-central1-b = "10.40.20.0/24"
}

# Documentation-only CIDR. Replace with the corporate VPN/proxy CIDR before
# a real apply; no SSH port is opened by this configuration.
allowed_ingress_cidrs = ["192.0.2.0/24"]

image_family     = "ubuntu-2204-lts"
vm_platform_id   = "standard-v3"
vm_cores         = 2
vm_memory_gb     = 4
vm_core_fraction = 100

boot_disk_type    = "network-ssd"
boot_disk_size_gb = 32
data_disk_type    = "network-ssd"
data_disk_size_gb = 64

listener_port    = 80
application_port = 80

preemptible         = false
deletion_protection = false
