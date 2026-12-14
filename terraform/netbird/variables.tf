variable "runner_address" {
  description = "Private address of the runner VM exposed through proxmox-host."
  type        = string
}

variable "snowcast_address" {
  description = "The snowcast VM's address on pve's host-only bridge (terraform/snowcast-host)."
  type        = string
  default     = "10.10.20.2/32"
}
