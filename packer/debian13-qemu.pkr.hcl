packer {
  required_plugins {
    qemu = {
      source  = "github.com/hashicorp/qemu"
      version = ">= 1.1.0"
    }
    ansible = {
      source  = "github.com/hashicorp/ansible"
      version = ">= 1.2.0"
    }
  }
}

variable "vm_name"      { type = string, default = "debian-13-base" }
variable "ssh_username" { type = string, default = "developer" }
variable "ssh_password" { type = string, default = "developer" } // only used if you keep password auth enabled
variable "disk_size"    { type = string, default = "20G" }
variable "memory"       { type = number, default = 2048 }
variable "cpus"         { type = number, default = 2 }

source "qemu" "debian13" {
  vm_name              = var.vm_name
  accelerator          = "kvm"
  format               = "qcow2"
  output_directory     = "../output"
  disk_size            = var.disk_size

  iso_url              = "REPLACE_WITH_DEBIAN_13_NETINST_ISO_URL_OR_LOCAL_PATH"
  iso_checksum         = "sha256:REPLACE_WITH_SHA256"

  headless             = true
  ssh_username         = var.ssh_username
  ssh_password         = var.ssh_password
  ssh_timeout          = "30m"

  http_directory       = "http"
  boot_wait            = "5s"

  # Serial console makes installs more reliable in headless mode.
  qemuargs = [
    ["-m", "${var.memory}"],
    ["-smp", "${var.cpus}"],
    ["-display", "none"],
    ["-serial", "stdio"],
    ["-device", "virtio-net,netdev=net0"],
    ["-netdev", "user,id=net0,hostfwd=tcp::{{ .SSHHostPort }}-:22"],
    ["-device", "virtio-rng-pci"],
  ]

  boot_command = [
    "<esc><wait>",
    "auto ",
    "url=http://{{ .HTTPIP }}:{{ .HTTPPort }}/preseed.cfg ",
    "debian-installer=en_US ",
    "locale=en_US ",
    "kbd-chooser/method=us ",
    "netcfg/get_hostname=${var.vm_name} ",
    "console=ttyS0,115200n8 ",
    "---<enter>"
  ]

  shutdown_command = "echo '${var.ssh_password}' | sudo -S shutdown -P now"
}

build {
  sources = ["source.qemu.debian13"]

  provisioner "ansible" {
    playbook_file = "../ansible/playbook.yml"
    user          = var.ssh_username

    # If you rely on password auth during install, keep this:
    extra_arguments = [
      "-e", "ansible_password=${var.ssh_password}",
      "-e", "ansible_become_password=${var.ssh_password}"
    ]
  }
}
