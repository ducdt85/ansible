##  Create 2 QCOW2 Virtual Disk Images on the Host
Run these commands on your host machine (replace <vm-name> with your actual libvirt domain name from virsh list --all, e.g., minio_minio-01):
```bash
sudo qemu-img create -f qcow2 /var/lib/libvirt/images/<vm-name>-disk1.qcow2 20G
sudo qemu-img create -f qcow2 /var/lib/libvirt/images/<vm-name>-disk2.qcow2 20G
```

## Attach the Disks to the Running VM
Attach both images as vdb and vdc using --persistent (so they remain attached across vagrant reload or reboots):

```bash
sudo virsh attach-disk <vm-name> \
  --source /var/lib/libvirt/images/<vm-name>-disk1.qcow2 \
  --target vdb \
  --driver qemu \
  --subdriver qcow2 \
  --targetbus virtio \
  --persistent

sudo virsh attach-disk <vm-name> \
  --source /var/lib/libvirt/images/<vm-name>-disk2.qcow2 \
  --target vdc \
  --driver qemu \
  --subdriver qcow2 \
  --targetbus virtio \
  --persistent
```
Repeat steps 1 and 2 for each VM in your cluster (e.g., minio-01 and minio-02)

## Verify Inside the Vagrant VM
SSH into the VM (vagrant ssh <vm-name>) and verify the new raw block devices appear:
```bash
lsblk
```
You should now see /dev/vdb and /dev/vdc (20G each, with no partitions or mountpoints), ready for your Ansible storage.yml role to format as XFS and mount to /mnt/disk1 and /mnt/disk2

Note: If you are using VirtualBox instead of libvirt/KVM (for example, if /dev/vda came from a custom QEMU box), use VBoxManage createmedium disk and VBoxManage storageattach instead.