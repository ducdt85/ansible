# MinIO Cluster Disk Setup & Deployment Guide

This guide covers attaching dedicated virtual data disks to your Vagrant (KVM/libvirt) VMs and running the Ansible playbook to provision the MinIO cluster.

---

## Prerequisites

* **Host tools**: `qemu-img` and `virsh` installed on the KVM/libvirt host.
* **Target VMs**: Running or defined Vagrant VMs (e.g., `minio-01`, `minio-02`).

> **Note:** If you are using VirtualBox instead of libvirt/KVM, use `VBoxManage createmedium disk` and `VBoxManage storageattach` rather than the `qemu-img` and `virsh` commands below.

---

## Step 1: Create Virtual Disk Images on the Host

1. Find the exact libvirt domain name for each VM (for example, `minio_minio-01`):

```bash
virsh list --all
```

2. Create two 20 GB `qcow2` disk images per VM (replace `<domain-name>` with the actual libvirt domain name):

```bash
sudo qemu-img create -f qcow2 /var/lib/libvirt/images/<domain-name>-disk1.qcow2 20G
sudo qemu-img create -f qcow2 /var/lib/libvirt/images/<domain-name>-disk2.qcow2 20G
```

---

## Step 2: Attach Disks to the VM

Attach both images as `vdb` and `vdc`. Using `--persistent` ensures the disks stay attached across `vagrant reload` and VM reboots:

```bash
sudo virsh attach-disk <domain-name> \
  --source /var/lib/libvirt/images/<domain-name>-disk1.qcow2 \
  --target vdb \
  --driver qemu \
  --subdriver qcow2 \
  --targetbus virtio \
  --persistent

sudo virsh attach-disk <domain-name> \
  --source /var/lib/libvirt/images/<domain-name>-disk2.qcow2 \
  --target vdc \
  --driver qemu \
  --subdriver qcow2 \
  --targetbus virtio \
  --persistent
```

Example:
```bash
# Create 10G disk images
sudo qemu-img create -f qcow2 /var/lib/libvirt/images/vagrant-k8s_k8s-worker-2-disk1.qcow2 10G
sudo qemu-img create -f qcow2 /var/lib/libvirt/images/vagrant-k8s_k8s-worker-2-disk2.qcow2 10G
sudo qemu-img create -f qcow2 /var/lib/libvirt/images/vagrant-k8s_k8s-worker-3-disk1.qcow2 10G
sudo qemu-img create -f qcow2 /var/lib/libvirt/images/vagrant-k8s_k8s-worker-3-disk2.qcow2 10G

# Attach disks to k8s-worker-2 (vdb and vdc)
sudo virsh attach-disk vagrant-k8s_k8s-worker-2 \
  --source /var/lib/libvirt/images/vagrant-k8s_k8s-worker-2-disk1.qcow2 \
  --target vdb \
  --driver qemu \
  --subdriver qcow2 \
  --targetbus virtio \
  --persistent

sudo virsh attach-disk vagrant-k8s_k8s-worker-2 \
  --source /var/lib/libvirt/images/vagrant-k8s_k8s-worker-2-disk2.qcow2 \
  --target vdc \
  --driver qemu \
  --subdriver qcow2 \
  --targetbus virtio \
  --persistent

# Attach disks to k8s-worker-3 (vdb and vdc)
sudo virsh attach-disk vagrant-k8s_k8s-worker-3 \
  --source /var/lib/libvirt/images/vagrant-k8s_k8s-worker-3-disk1.qcow2 \
  --target vdb \
  --driver qemu \
  --subdriver qcow2 \
  --targetbus virtio \
  --persistent

sudo virsh attach-disk vagrant-k8s_k8s-worker-3 \
  --source /var/lib/libvirt/images/vagrant-k8s_k8s-worker-3-disk2.qcow2 \
  --target vdc \
  --driver qemu \
  --subdriver qcow2 \
  --targetbus virtio \
  --persistent

vagrant snapshot save k8s-worker-2 before-minio
vagrant snapshot save k8s-worker-3 before-minio 
vagrant up k8s-worker-2 k8s-worker-3

vagrant snapshot restore k8s-worker-2 before-minio
vagrant snapshot restore k8s-worker-3 before-minio
```

> **Important:** Repeat **Step 1** and **Step 2** for every node in your cluster (`minio-01`, `minio-02`, etc.).

---

## Step 3: Verify Block Devices Inside the VM

SSH into each Vagrant VM and confirm the raw disks are visible:

```bash
vagrant ssh <vm-name>
lsblk
```

Expected result:

* `/dev/vdb` (`20G`) and `/dev/vdc` (`20G`) appear with no partitions or mount points.
* These devices are now ready for Ansible (`roles/minio/tasks/storage.yml`) to format with **XFS** and mount to `/mnt/disk1` and `/mnt/disk2`.

---

## Step 4: Run the Ansible Playbook

### Full Deployment

Provision packages, firewall rules, storage mounts, and MinIO configuration:

```bash
ansible-playbook -i inventories/staging/hosts playbooks/minio.yml \
  -Dv \
  -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy" \
  --vault-password-file .vault_pass
```

### Configuration-Only Update

Re-run only tasks tagged with `config`:

```bash
ansible-playbook -i inventories/staging/hosts playbooks/minio.yml \
  -Dv \
  -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy" \
  --vault-password-file .vault_pass \
  -t "config"
```