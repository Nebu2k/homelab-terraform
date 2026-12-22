# Throwaway Talos VM for the disaster recovery drill, off by default. Runbook:
# kubernetes-homelab/talos/RECOVERY.md.
#
#   terraform apply -var dr_probe=true    # build it
#   terraform apply                       # and it is gone again
#
# The VM gets an etcd snapshot of the real cluster and with it every credential
# in there. It must not reach the LAN, the backup buckets or anything else the
# real cluster talks to. Hence a bridge without an uplink, a subnet of its own,
# and as the only neighbour a helper container that does not forward packets. Its
# proxy lets the VM pull images and charts and nothing else.

variable "dr_probe" {
  description = "Build the throwaway VM and helper for the disaster recovery drill"
  type        = bool
  default     = false
}

locals {
  dr_probe = {
    count     = var.dr_probe ? 1 : 0
    vm_id     = 900
    helper_id = 901
    bridge    = "vmbr9"
    # Deliberately not the production subnet: if the isolation ever leaks, no
    # address collides with a real one.
    vm_ip     = "10.99.0.10"
    helper_ip = "10.99.0.1"
  }
}

# The bridge exists at runtime only. Written to /etc/network/interfaces it would
# survive a reboot, and every change to that file risks the uplink of the house.
resource "terraform_data" "dr_probe_bridge" {
  count = local.dr_probe.count

  input = {
    bridge = local.dr_probe.bridge
    host   = regex("^https?://([^:/]+)", var.proxmox_endpoint)[0]
    user   = var.proxmox_ssh_username
    key    = var.proxmox_ssh_private_key
  }

  connection {
    type        = "ssh"
    host        = self.input.host
    user        = self.input.user
    private_key = file(pathexpand(self.input.key))
    agent       = false
  }

  # Without IPv6 on the host side: a link-local address would put the Proxmox
  # API within reach of the VM.
  provisioner "remote-exec" {
    inline = [
      "set -e",
      "ip link show ${self.input.bridge} >/dev/null 2>&1 || ip link add ${self.input.bridge} type bridge",
      "sysctl -qw net.ipv6.conf.${self.input.bridge}.disable_ipv6=1",
      "ip link set ${self.input.bridge} up",
    ]
  }

  provisioner "remote-exec" {
    when   = destroy
    inline = ["ip link del ${self.input.bridge} 2>/dev/null || true"]
  }
}

resource "proxmox_virtual_environment_container" "dr_probe_helper" {
  count = local.dr_probe.count

  node_name   = var.proxmox_node
  vm_id       = local.dr_probe.helper_id
  description = "Helper of the disaster recovery drill, see dr-probe.tf. Safe to delete."
  tags        = ["dr-probe", "terraform"]

  unprivileged  = true
  start_on_boot = false
  started       = true

  cpu {
    cores = 2
  }

  memory {
    dedicated = 512
    swap      = 0
  }

  # Holds the copy of the Longhorn backups the drill restores from.
  disk {
    datastore_id = "local-lvm"
    size         = 32
  }

  operating_system {
    template_file_id = proxmox_download_file.alpine_lxc_template.id
    type             = "alpine"
  }

  initialization {
    hostname = "dr-probe-helper"

    ip_config {
      ipv4 {
        address = "dhcp"
      }
    }

    ip_config {
      ipv4 {
        address = "${local.dr_probe.helper_ip}/24"
      }
    }

    # The gateway and not Blocky, whose rewrite would point at the LAN.
    dns {
      servers = [local.blocky_lxc.ipv4_gateway]
    }
  }

  network_interface {
    name   = "eth0"
    bridge = var.talos_vm_network_bridge
  }

  network_interface {
    name   = "eth1"
    bridge = local.dr_probe.bridge
  }

  depends_on = [terraform_data.dr_probe_bridge]
}

resource "terraform_data" "dr_probe_helper_provision" {
  count = local.dr_probe.count

  triggers_replace = {
    container = proxmox_virtual_environment_container.dr_probe_helper[0].id
    script    = sha256(file("${path.module}/dr-probe/helper.sh.tftpl"))
    allowlist = sha256(file("${path.module}/dr-probe/allowlist"))
  }

  connection {
    type        = "ssh"
    host        = regex("^https?://([^:/]+)", var.proxmox_endpoint)[0]
    user        = var.proxmox_ssh_username
    private_key = file(pathexpand(var.proxmox_ssh_private_key))
    agent       = false
  }

  provisioner "remote-exec" {
    inline = [templatefile("${path.module}/dr-probe/helper.sh.tftpl", {
      vmid      = local.dr_probe.helper_id
      helper_ip = local.dr_probe.helper_ip
      vm_ip     = local.dr_probe.vm_ip
      allowlist = file("${path.module}/dr-probe/allowlist")
    })]
  }
}

# Deliberately without the machine config: passed in here, the CAs of the real
# cluster would end up in the Terraform state. The VM boots into maintenance mode
# on its static address and gets the config through talosctl.
resource "proxmox_virtual_environment_vm" "dr_probe" {
  count = local.dr_probe.count

  name        = "dr-probe"
  description = "Disaster recovery drill, see dr-probe.tf. Safe to delete."
  node_name   = var.proxmox_node
  vm_id       = local.dr_probe.vm_id
  tags        = ["dr-probe", "terraform"]

  on_boot         = false
  started         = true
  stop_on_destroy = true

  machine = "q35"
  bios    = "seabios"

  cpu {
    cores = 4
    type  = "host"
  }

  # 6 GB on top of talos-cp-1 keeps the host below the 85 percent at which
  # NodeHighMemory fires.
  memory {
    dedicated = 6144
  }

  # Not nvme-2tb: that is the disk under the etcd member on talos-cp-1.
  disk {
    datastore_id = "local-lvm"
    interface    = "scsi0"
    size         = 80
    file_format  = "raw"
    discard      = "on"
    ssd          = true
    file_id      = proxmox_download_file.talos_nocloud_image.id
  }

  network_device {
    bridge = local.dr_probe.bridge
  }

  initialization {
    datastore_id = "local-lvm"

    ip_config {
      ipv4 {
        address = "${local.dr_probe.vm_ip}/24"
        gateway = local.dr_probe.helper_ip
      }
    }
  }

  serial_device {}

  operating_system {
    type = "l26"
  }

  # The agent never reports an address in maintenance mode, Terraform would wait
  # for it until the timeout.
  agent {
    enabled = false
  }

  depends_on = [terraform_data.dr_probe_helper_provision]
}
