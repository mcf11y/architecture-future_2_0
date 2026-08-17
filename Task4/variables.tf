variable "project_name" {
  description = "Lowercase prefix used for all resource names."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,29}$", var.project_name))
    error_message = "project_name must be 3-30 lowercase letters, digits or hyphens and start with a letter."
  }
}

variable "environment" {
  description = "Environment label."
  type        = string

  validation {
    condition     = contains(["lab", "dev", "stage", "prod"], var.environment)
    error_message = "environment must be lab, dev, stage or prod."
  }
}

variable "region_id" {
  description = "Yandex Cloud region for the network load balancer."
  type        = string

  validation {
    condition     = can(regex("^ru-central1$", var.region_id))
    error_message = "This project is prepared for the ru-central1 region."
  }
}

variable "default_zone" {
  description = "Default provider zone; it must also be present in app_subnets."
  type        = string

  validation {
    condition     = can(regex("^ru-central1-[a-z]$", var.default_zone))
    error_message = "default_zone must look like ru-central1-a."
  }
}

variable "app_subnets" {
  description = "Map of availability zone to a unique private application subnet CIDR."
  type        = map(string)

  validation {
    condition = (
      length(var.app_subnets) >= 2 &&
      length(distinct(values(var.app_subnets))) == length(var.app_subnets) &&
      alltrue([for zone in keys(var.app_subnets) : can(regex("^ru-central1-[a-z]$", zone))]) &&
      alltrue([for cidr in values(var.app_subnets) : can(cidrnetmask(cidr))])
    )
    error_message = "Declare at least two zones with distinct valid CIDRs."
  }
}

variable "allowed_ingress_cidrs" {
  description = "CIDRs allowed to reach the portal listener; replace documentation ranges before apply."
  type        = list(string)

  validation {
    condition     = length(var.allowed_ingress_cidrs) > 0 && alltrue([for cidr in var.allowed_ingress_cidrs : can(cidrnetmask(cidr)) && cidr != "0.0.0.0/0"])
    error_message = "allowed_ingress_cidrs must contain valid IPv4 CIDRs."
  }
}

variable "image_family" {
  description = "Public Linux image family resolved at plan time."
  type        = string
}

variable "vm_platform_id" {
  description = "Compute Cloud hardware platform; this lab validates standard-v3 shapes."
  type        = string

  validation {
    condition     = var.vm_platform_id == "standard-v3"
    error_message = "vm_platform_id must be standard-v3 for the validated shape matrix."
  }
}

variable "vm_cores" {
  description = "vCPU count for each portal VM."
  type        = number

  validation {
    condition     = contains([2, 4, 6, 8], var.vm_cores)
    error_message = "vm_cores must be one of 2, 4, 6 or 8."
  }
}

variable "vm_memory_gb" {
  description = "RAM in GiB for each portal VM."
  type        = number

  validation {
    condition     = var.vm_memory_gb >= 2 && var.vm_memory_gb <= 64
    error_message = "vm_memory_gb must be between 2 and 64."
  }
}

variable "vm_core_fraction" {
  description = "Guaranteed vCPU performance percentage."
  type        = number

  validation {
    condition     = contains([20, 50, 100], var.vm_core_fraction)
    error_message = "vm_core_fraction must be 20, 50 or 100."
  }
}

variable "boot_disk_type" {
  description = "Boot disk type."
  type        = string

  validation {
    condition     = contains(["network-hdd", "network-ssd"], var.boot_disk_type)
    error_message = "boot_disk_type must be network-hdd or network-ssd."
  }
}

variable "boot_disk_size_gb" {
  description = "Boot disk size in GiB."
  type        = number

  validation {
    condition     = var.boot_disk_size_gb >= 20
    error_message = "boot_disk_size_gb must be at least 20 GiB."
  }
}

variable "data_disk_type" {
  description = "Attached data disk type. Non-replicated disks are intentionally rejected."
  type        = string

  validation {
    condition     = contains(["network-hdd", "network-ssd"], var.data_disk_type)
    error_message = "data_disk_type must be replicated network-hdd or network-ssd."
  }
}

variable "data_disk_size_gb" {
  description = "Per-node cache and telemetry buffer disk size in GiB."
  type        = number

  validation {
    condition     = var.data_disk_size_gb >= 32
    error_message = "data_disk_size_gb must be at least 32 GiB."
  }
}

variable "listener_port" {
  description = "External NLB listener port."
  type        = number

  validation {
    condition     = var.listener_port >= 1 && var.listener_port <= 32767
    error_message = "listener_port must be in the Yandex NLB range 1-32767."
  }
}

variable "application_port" {
  description = "Private VM application and health-check port."
  type        = number

  validation {
    condition     = var.application_port >= 1 && var.application_port <= 32767
    error_message = "application_port must be in the range 1-32767."
  }
}

variable "preemptible" {
  description = "Use interruptible VMs. Keep false for service-quality workloads."
  type        = bool
}

variable "deletion_protection" {
  description = "Protect the NLB from accidental deletion. False simplifies lab teardown."
  type        = bool
}
