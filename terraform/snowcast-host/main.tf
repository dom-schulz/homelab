locals {
  host_ip = split("/", var.host_address)[0]
  # One key per line; blank lines and comments are skipped.
  admin_keys = [
    for line in split("\n", file(coalesce(var.admin_keys_file, "${path.module}/../../admin-keys.pub"))) : trimspace(line)
    if trimspace(line) != "" && !startswith(trimspace(line), "#")
  ]
}

# Own file name, so this root and runner-template never manage the same image.
resource "proxmox_download_file" "ubuntu_cloud_image" {
  content_type = "iso"
  datastore_id = var.image_storage
  node_name    = var.proxmox_node
  file_name    = "noble-server-cloudimg-amd64-snowcast.img"
  url          = "https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img"
  overwrite    = false # a newer upstream image must not replace the VM
}

resource "proxmox_virtual_environment_file" "cloud_init" {
  content_type = "snippets"
  datastore_id = var.snippet_storage
  node_name    = var.proxmox_node
  source_raw {
    file_name = "${var.hostname}-cloud-init.yaml"
    data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
      hostname       = var.hostname
      admin_username = var.admin_username
      admin_keys = concat(local.admin_keys, var.deploy_public_key == null ? [] : [
        "restrict,command=\"/opt/snowcast/scripts/prod.sh ssh\" ${var.deploy_public_key}",
      ])
      swarm_address      = local.host_ip
      swarm_address_pool = var.swarm_address_pool
    })
  }
}

# Long-lived and stateful (the Postgres volume), so it is never replaced.
resource "proxmox_virtual_environment_vm" "snowcast" {
  name            = var.hostname
  vm_id           = var.vm_id
  node_name       = var.proxmox_node
  description     = "snowcast: one-node Docker Swarm, deployed by hand."
  tags            = ["snowcast"]
  on_boot         = true
  started         = true
  stop_on_destroy = true

  cpu {
    cores = var.cpu_cores
    type  = "host"
  }
  memory {
    dedicated = var.memory_mb
  }
  agent {
    enabled = true
    wait_for_ip {
      disabled = true # cloud-init installs the agent after first boot
    }
  }
  disk {
    datastore_id = var.vm_storage
    file_id      = proxmox_download_file.ubuntu_cloud_image.id
    interface    = "scsi0"
    size         = var.disk_gb
    file_format  = "raw"
    iothread     = true
    discard      = "on"
  }
  scsi_hardware = "virtio-scsi-single"
  boot_order    = ["scsi0"]

  initialization {
    datastore_id      = var.vm_storage
    user_data_file_id = proxmox_virtual_environment_file.cloud_init.id
    dns {
      servers = var.dns_servers
    }
    ip_config {
      ipv4 {
        address = "dhcp"
      }
    }
    ip_config {
      ipv4 {
        address = var.host_address # no gateway: pve is the only peer here
      }
    }
  }

  network_device {
    bridge   = var.network_bridge
    model    = "virtio"
    firewall = true
  }
  network_device {
    bridge   = var.host_bridge
    model    = "virtio"
    firewall = true
  }

  lifecycle {
    prevent_destroy = true
    # cloud-init runs once; later changes are made on the host.
    ignore_changes = [disk[0].file_id, initialization[0].user_data_file_id]
  }
}

resource "proxmox_virtual_environment_firewall_options" "snowcast" {
  node_name     = var.proxmox_node
  vm_id         = proxmox_virtual_environment_vm.snowcast.vm_id
  enabled       = true
  dhcp          = true
  ndp           = false # IPv6 is rejected anyway
  radv          = false
  macfilter     = true
  input_policy  = "DROP"
  output_policy = "ACCEPT"
}

# Rules match in order. In: SSH from pve's host_bridge address and runners, and
# perf_source while load testing. Out: DNS, the monitoring box (Alloy pushes),
# then drop private, NetBird and link-local IPv4 and reject IPv6, as for the
# runners. The rest of IPv4 (GitHub, Docker Hub, Cloudflare, weather APIs) is
# allowed by the outbound policy.
resource "proxmox_virtual_environment_firewall_rules" "snowcast" {
  node_name = var.proxmox_node
  vm_id     = proxmox_virtual_environment_vm.snowcast.vm_id

  rule {
    type    = "in"
    action  = "ACCEPT"
    iface   = "net1"
    source  = var.ssh_source
    proto   = "tcp"
    dport   = "22"
    comment = "SSH, admin workstation over NetBird via pve"
  }
  rule {
    type    = "in"
    action  = "ACCEPT"
    iface   = "net1"
    source  = var.runner_sources
    proto   = "tcp"
    dport   = "22"
    comment = "SSH, runner deploys (forced-command key)"
  }
  dynamic "rule" {
    for_each = var.perf_source == null ? [] : [var.perf_source]
    content {
      type    = "in"
      action  = "ACCEPT"
      iface   = "net0"
      source  = rule.value
      proto   = "tcp"
      dport   = "8080"
      comment = "snowcast perf mode, while load testing"
    }
  }
  dynamic "rule" {
    for_each = setproduct(var.dns_servers, ["udp", "tcp"])
    content {
      type    = "out"
      action  = "ACCEPT"
      dest    = rule.value[0]
      proto   = rule.value[1]
      dport   = "53"
      comment = "DNS"
    }
  }
  dynamic "rule" {
    for_each = var.monitoring_address == null ? [] : [var.monitoring_address]
    content {
      type    = "out"
      action  = "ACCEPT"
      iface   = "net0"
      dest    = rule.value
      proto   = "tcp"
      dport   = "3100,9090"
      comment = "Alloy push to the monitoring box"
    }
  }
  dynamic "rule" {
    for_each = var.blocked_ipv4
    content {
      type    = "out"
      action  = "DROP"
      dest    = rule.value
      comment = "No local network access"
    }
  }
  rule {
    type    = "out"
    action  = "REJECT"
    dest    = "::/0"
    comment = "No IPv6"
  }

  depends_on = [proxmox_virtual_environment_firewall_options.snowcast]
}
