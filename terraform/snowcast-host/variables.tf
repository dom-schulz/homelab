variable "proxmox_api_url" {
  type = string
}

variable "proxmox_insecure_tls" {
  type    = bool
  default = false
}

variable "proxmox_node" {
  type = string
}

variable "proxmox_ssh_address" {
  type = string
}

variable "proxmox_ssh_username" {
  type    = string
  default = "root"
}

variable "vm_storage" {
  type    = string
  default = "local-lvm"
}

variable "image_storage" {
  type    = string
  default = "local"
}

variable "snippet_storage" {
  type    = string
  default = "local"
}

variable "vm_id" {
  type = number
}

variable "hostname" {
  type    = string
  default = "snowcast"
}

variable "network_bridge" {
  description = "Internet access, by DHCP."
  type        = string
  default     = "vmbr0"
}

variable "dns_servers" {
  description = "Resolvers the VM may reach on port 53, usually the LAN router."
  type        = list(string)
  default     = ["10.0.0.1"]
}

variable "host_bridge" {
  description = "Bridge with no physical port that joins pve and this VM only."
  type        = string
  default     = "vmbr2"
}

variable "host_address" {
  description = "The VM's static address on host_bridge, in CIDR notation. Also Swarm's advertise address."
  type        = string
  default     = "10.10.20.2/24"
}

variable "ssh_source" {
  description = "pve's address on host_bridge. NetBird traffic is masqueraded to it."
  type        = string
  default     = "10.10.20.1"
}

variable "swarm_address_pool" {
  description = "Swarm's default 10.0.0.0/8 overlaps the LAN; keep clear of it and of snowcast's 10.77.0.0/24."
  type        = string
  default     = "10.78.0.0/16"
}

variable "blocked_ipv4" {
  description = "Destinations the VM may not reach: private, CGNAT/NetBird and link-local ranges."
  type        = list(string)
  default     = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "100.64.0.0/10", "169.254.0.0/16"]
}

variable "admin_username" {
  type    = string
  default = "ubuntu"
}

variable "admin_keys_file" {
  description = "SSH public keys for admin_username, one per line. Only read at first boot."
  type        = string
  default     = null # admin-keys.pub at the repository root
}

variable "cpu_cores" {
  type    = number
  default = 2
}

variable "memory_mb" {
  type    = number
  default = 3072 # 1 GiB ran out once the NBM ingest and oauth2-proxy arrived (2026-12-23); start-first rollouts briefly run two of each service
}

variable "disk_gb" {
  type    = number
  default = 20
}

variable "runner_sources" {
  description = "Runner deploy addresses on host_bridge; the controller gives VMID 9200+n 10.10.20.(100+n)."
  type        = string
  default     = "10.10.20.100-10.10.20.109"
}

variable "deploy_public_key" {
  description = "Runners' deploy key, limited to scripts/prod.sh ssh. Only read at first boot."
  type        = string
  default     = null
}

variable "perf_source" {
  description = "A LAN address allowed to snowcast's perf mode (TCP 8080 on net0) while load testing; null closes it."
  type        = string
  default     = null
}

variable "monitoring_address" {
  description = "The monitoring box's LAN address; snowcast's Alloy pushes to its TCP 3100 (Loki) and 9090 (Prometheus). null blocks it."
  type        = string
  default     = null
}
