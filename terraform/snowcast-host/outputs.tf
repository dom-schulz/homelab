output "vm_id" {
  value = proxmox_virtual_environment_vm.snowcast.vm_id
}

output "ssh_target" {
  description = "Reached over NetBird through pve."
  value       = "${var.admin_username}@${local.host_ip}"
}
