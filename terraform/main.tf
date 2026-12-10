locals {
  todos = {
    web01 = { vmid = 110, ip = "10.10.10.10", memoria = 1024, disco = 8 }
    db01  = { vmid = 120, ip = "10.10.10.20", memoria = 1024, disco = 8 }
  }

  servidores = var.plan == "basico" ? { web01 = local.todos.web01 } : local.todos
}

resource "proxmox_virtual_environment_container" "servidor" {
  for_each = local.servidores

  node_name = var.pve_node
  vm_id     = each.value.vmid

  initialization {
    hostname = each.key

    ip_config {
      ipv4 {
        address = "${each.value.ip}/24"
        gateway = "10.10.10.1"
      }
    }

    dns {
      servers = ["1.1.1.1"]
      domain  = "autoflow.local"
    }

    user_account {
      password = var.ct_password
      keys     = [var.ssh_public_key]
    }
  }

  operating_system {
    template_file_id = "local:vztmpl/debian-12-standard_12.12-1_amd64.tar.zst"
    type             = "debian"
  }

  cpu {
    cores = 1
  }

  memory {
    dedicated = each.value.memoria
  }

  disk {
    datastore_id = "local-lvm"
    size         = each.value.disco
  }

  network_interface {
    name   = "eth0"
    bridge = "vmbr1"
  }

  unprivileged = true
  started      = true
}
