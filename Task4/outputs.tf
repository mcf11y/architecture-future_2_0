output "network" {
  description = "VPC and outbound routing identifiers."
  value = {
    network_id     = yandex_vpc_network.portal.id
    route_table_id = yandex_vpc_route_table.egress.id
    nat_gateway_id = yandex_vpc_gateway.egress.id
  }
}

output "private_subnets" {
  description = "Private application subnet IDs and CIDRs by availability zone."
  value = {
    for zone, subnet in yandex_vpc_subnet.app : zone => {
      id   = subnet.id
      cidr = subnet.v4_cidr_blocks[0]
    }
  }
}

output "portal_nodes" {
  description = "Portal VM IDs, private IPs and attached data disks."
  value = {
    for zone, instance in yandex_compute_instance.portal : zone => {
      instance_id  = instance.id
      private_ip   = instance.network_interface[0].ip_address
      data_disk_id = yandex_compute_disk.portal_data[zone].id
    }
  }
}

output "load_balancer" {
  description = "External portal entry point allocated by Yandex Network Load Balancer."
  value = {
    id               = yandex_lb_network_load_balancer.portal.id
    target_group_ids = { for zone, group in yandex_lb_target_group.portal : zone => group.id }
    address = try(one(flatten([
      for listener in yandex_lb_network_load_balancer.portal.listener : [
        for address_spec in listener.external_address_spec : address_spec.address
      ]
    ])), null)
    port = var.listener_port
  }
}

output "security_group_id" {
  description = "Security group attached to every private portal node."
  value       = yandex_vpc_security_group.portal_nodes.id
}
