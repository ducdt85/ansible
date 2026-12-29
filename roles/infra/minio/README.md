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
sudo qemu-img create -f qcow2 /var/lib/libvirt/images/vagrant-k8s_k8s-worker-1-disk1.qcow2 10G
sudo qemu-img create -f qcow2 /var/lib/libvirt/images/vagrant-k8s_k8s-worker-1-disk2.qcow2 10G
sudo qemu-img create -f qcow2 /var/lib/libvirt/images/vagrant-k8s_k8s-worker-2-disk1.qcow2 10G
sudo qemu-img create -f qcow2 /var/lib/libvirt/images/vagrant-k8s_k8s-worker-2-disk2.qcow2 10G

# Attach disks to k8s-worker-1 k8s-worker-2 (vdb and vdc)
sudo virsh attach-disk vagrant-k8s_k8s-worker-1 \
  --source /var/lib/libvirt/images/vagrant-k8s_k8s-worker-1-disk1.qcow2 \
  --target vdb \
  --driver qemu \
  --subdriver qcow2 \
  --targetbus virtio \
  --persistent

sudo virsh attach-disk vagrant-k8s_k8s-worker-1 \
  --source /var/lib/libvirt/images/vagrant-k8s_k8s-worker-1-disk2.qcow2 \
  --target vdc \
  --driver qemu \
  --subdriver qcow2 \
  --targetbus virtio \
  --persistent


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

vagrant snapshot save k8s-worker-1 before-minio
vagrant snapshot save k8s-worker-2 before-minio 
vagrant up k8s-worker-1 k8s-worker-2

vagrant snapshot restore k8s-worker-1 before-minio
vagrant snapshot restore k8s-worker-2 before-minio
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

---

## Checking 

Để kiểm tra cụm **MinIO Cluster** hoạt động ổn định và đúng cấu hình sau khi chạy xong Ansible playbook, bạn thực hiện tuần tự các bước kiểm tra từ tầng hạ tầng (OS/Disk) đến dịch vụ (Service/API) và dữ liệu (Replication/Read-Write) dưới đây:

* * * * *

1\. Kiểm tra ổ đĩa và Mount points (Tầng OS)

SSH vào từng node (`minio-01`, `minio-02`, ...) để đảm bảo ổ đĩa đã được format chuẩn **XFS**, mount đúng đường dẫn và tự động mount lại khi reboot:

bash

```
# Kiểm tra định dạng XFS và điểm mount /mnt/disk1, /mnt/disk2
df -Th | grep /mnt/disk

# Kiểm tra cấu hình tự động mount trong /etc/fstab (nên dùng UUID)
grep /mnt/disk /etc/fstab

# Kiểm tra quyền sở hữu thư mục (phải thuộc về user chạy minio, thường là minio-user)
ls -ld /mnt/disk1 /mnt/disk2

```

Hãy thận trọng khi sử dụng mã.

*Kết quả mong đợi:* Cả 2 ổ đều hiện `xfs`, quyền sở hữu thuộc user/group của MinIO và có mặt trong `/etc/fstab`.

* * * * *

2\. Kiểm tra dịch vụ MinIO và Port (Tầng Service)

Xác nhận `systemd` service đang chạy ổn định và không có lỗi khởi động hoặc lỗi kết nối giữa các node:

bash

```
# Kiểm tra trạng thái service
sudo systemctl status minio

# Xem log khởi động (tìm các cảnh báo về quyền truy cập hoặc kết nối peer)
sudo journalctl -u minio -n 50 --no-pager

# Kiểm tra các port đang lắng nghe (thường là 9000 cho API và 9001 cho Console)
sudo ss -tulpn | grep minio

```

Hãy thận trọng khi sử dụng mã.

*Kết quả mong đợi:* Trạng thái `active (running)`, log hiển thị đầy đủ số lượng drives online (ví dụ: `4 drives online, 0 drives offline` nếu có 2 node x 2 disk).

* * * * *

3\. Kiểm tra Healthcheck qua HTTP API

Chạy lệnh `curl` từ máy host (hoặc từ node bất kỳ trong cụm) để kiểm tra tình trạng sẵn sàng của từng node:

bash

```
# Kiểm tra node sẵn sàng nhận traffic (trả về HTTP 200 OK)
curl -I http://<IP_NODE_1>:9000/minio/health/live

# Kiểm tra khả năng đọc/ghi của cụm (trả về HTTP 200 OK)
curl -I http://<IP_NODE_1>:9000/minio/health/cluster

```

Hãy thận trọng khi sử dụng mã.

> **Lưu ý:** Nếu endpoint `/minio/health/cluster` trả về mã `503 Service Unavailable`, nghĩa là cụm chưa đạt đủ số lượng ổ đĩa tối thiểu (quorum) hoặc tường lửa đang chặn giao tiếp giữa các node.

* * * * *

4\. Kiểm tra qua MinIO Client (`mc`) (Quan trọng nhất)

Sử dụng công cụ `mc` (trên máy host hoặc cài sẵn trên node) để kiểm tra trạng thái chi tiết của toàn cụm và test ghi/xóa dữ liệu thực tế:

```
# 1. Khai báo alias kết nối tới cụm
mc alias set myminio http://<IP_NODE_1>:9000 <MINIO_ROOT_USER> <MINIO_ROOT_PASSWORD>

# 2. Kiểm tra tổng quan thông tin cụm, số node, số disk online/offline
mc admin info myminio

# 3. Tạo bucket thử nghiệm và upload file
mc mb myminio/test-bucket
echo "hello minio cluster" > /tmp/test.txt
mc cp /tmp/test.txt myminio/test-bucket/

# 4. Kiểm tra dữ liệu đã được phân tán (Erasure Coding) xuống đĩa vật lý trên CẢ 2 NODE
# (Chạy trên từng node để xác nhận file part.1 xuất hiện ở cả 2 máy)
ls -la /mnt/disk1/test-bucket/test.txt/ /mnt/disk2/test-bucket/test.txt/

# 5. Dọn dẹp dữ liệu test
mc rb --force myminio/test-bucket
rm -f /tmp/test.txt

```

Using AWS CLI (aws s3)
```
# Export MinIO credentials
export AWS_ACCESS_KEY_ID=<MINIO_ROOT_USER>
export AWS_SECRET_ACCESS_KEY=<MINIO_ROOT_PASSWORD>

# Create bucket
aws --endpoint-url http://<LB_IP_OR_VIP>:9000 s3 mb s3://itlabvn-demo

# Upload and list file
echo "hello minio" > /tmp/test.txt
aws --endpoint-url http://<LB_IP_OR_VIP>:9000 s3 cp /tmp/test.txt s3://itlabvn-demo/
aws --endpoint-url http://<LB_IP_OR_VIP>:9000 s3 ls s3://itlabvn-demo/
```

* * * * *

5\. Kiểm tra Web Console & Khả năng chịu lỗi (Failover)

-   **Web Console:** Truy cập `http://<IP_NODE_1>:9001`, đăng nhập bằng tài khoản root và vào mục **Monitoring -> Metrics** hoặc **Buckets** để xác nhận giao diện hiển thị đủ các server và dung lượng tổng của cụm.
-   **Test chịu lỗi (Tùy chọn):** Tắt thử dịch vụ trên 1 node (`sudo systemctl stop minio` trên `minio-02`), sau đó thử upload/download file trên `minio-01`. Nếu cụm vẫn đọc/ghi bình thường và tự đồng bộ lại (heal) sau khi bật lại `minio-02`, cụm của bạn đã hoạt động chuẩn xác.
