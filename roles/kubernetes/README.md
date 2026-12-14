# Ansible Role: `kubernetes`

Ansible Role triển khai cụm **Kubernetes** chuẩn production sử dụng `kubeadm` và `containerd 2.x`. Hỗ trợ tự động chuẩn bị hệ điều hành, khởi tạo Single-Master hoặc High-Availability (Multi-Master), cài đặt mạng CNI (Cilium, Calico, Flannel) và triển khai các Cluster Addons thiết yếu.

---

## 1. Yêu cầu hệ thống (Requirements)

### Máy điều khiển (Ansible Control Node)
* **Ansible Core:** `>= 2.16`
* **Python:** `>= 3.10`
* **Ansible Collections bắt buộc:**
  * `ansible.posix` (`>= 1.5.4`)
  * `community.general` (`>= 9.0.0`)

### Các máy chủ đích (Target Nodes)
* **Hệ điều hành hỗ trợ:**
  * Ubuntu `22.04 LTS` (Jammy) / `24.04 LTS` (Noble)
  * Debian `12` (Bookworm)
  * RHEL / Rocky Linux / AlmaLinux `9.x`
* **Yêu cầu Kernel & Runtime:**
  * Bắt buộc bật **cgroup v2** (`/sys/fs/cgroup/cgroup.controllers`)
  * Tối thiểu **2 vCPU**, **2 GB RAM** (khuyến nghị 4 GB RAM trở lên cho Control Plane)
  * Quyền truy cập `root` hoặc user có `sudo` không cần mật khẩu
  * Kết nối mạng thông suốt giữa các node trong cụm

---

## 2. Cấu trúc Inventory bắt buộc

Role tự động phân luồng tác vụ dựa trên hai nhóm inventory sau:

* `k8s_masters`: Danh sách các node Control Plane (node đầu tiên trong danh sách sẽ thực hiện `kubeadm init` và cài đặt CNI/Addons).
* `k8s_workers`: Danh sách các Worker node.

```ini
[k8s_masters]
k8s-master-01 ansible_host=192.168.1.101

[k8s_workers]
k8s-worker-01 ansible_host=192.168.1.111
k8s-worker-02 ansible_host=192.168.1.112

[k8s_cluster:children]
k8s_masters
k8s_workers
```

---

## 3. Biến cấu hình (Role Variables)

Toàn bộ giá trị mặc định được định nghĩa trong `defaults/main.yml` và có thể ghi đè trực tiếp trong playbook hoặc `group_vars`.

### Cấu hình lõi & Container Runtime

| Tên biến | Mặc định | Mô tả |
| :--- | :--- | :--- |
| `k8s_version` | `"1.37"` | Phiên bản nhánh Minor của Kubernetes (dùng để cấu hình repository). |
| `k8s_patch_version` | `"1.37.4-1.1"` | Phiên bản gói chi tiết cho `kubelet`, `kubeadm`, `kubectl`. |
| `k8s_cluster_name` | `"k8s-cluster"` | Tên định danh của cụm Kubernetes. |
| `k8s_pod_subnet` | `"10.244.0.0/16"` | Dải mạng CIDR cấp phát cho Pod. |
| `k8s_service_subnet` | `"10.96.0.0/12"` | Dải mạng CIDR cấp phát cho Kubernetes Service. |
| `k8s_control_plane_endpoint` | `""` | Địa chỉ IP/Domain của LoadBalancer (bắt buộc điền nếu chạy nhiều Master HA). |
| `k8s_containerd_version` | `"2.4.*"` | Phiên bản containerd runtime. |
| `k8s_systemd_cgroup` | `true` | Bật `SystemdCgroup = true` trong cấu hình `containerd`. |

### Mạng CNI & Hệ thống

| Tên biến | Mặc định | Mô tả |
| :--- | :--- | :--- |
| `k8s_cni_plugin` | `"cilium"` | Plugin mạng CNI sử dụng (`cilium`, `calico`, hoặc `flannel`). |
| `k8s_cilium_version` | `"1.20.5"` | Phiên bản Cilium CNI (khi `k8s_cni_plugin: cilium`). |
| `k8s_calico_version` | `"v3.33.0"` | Phiên bản Calico CNI (khi `k8s_cni_plugin: calico`). |
| `k8s_disable_swap` | `true` | Tự động tắt Swap và comment dòng swap trong `/etc/fstab`. |
| `k8s_disable_firewall` | `true` | Tự động dừng và vô hiệu hóa `ufw` (Debian) hoặc `firewalld` (RedHat). |
| `k8s_kernel_modules` | `['overlay', 'br_netfilter']` | Danh sách kernel modules cần nạp tự động khi khởi động. |
| `k8s_sysctl_params` | *(dict)* | Các tham số định tuyến IPv4/bridge truyền vào `/etc/sysctl.d/99-kubernetes-cri.conf`. |

### Cluster Addons

| Tên biến | Mặc định | Mô tả |
| :--- | :--- | :--- |
| `k8s_addons.metrics_server` | `true` | Cài đặt Metrics Server (hỗ trợ `kubectl top` và HPA). |
| `k8s_addons.ingress_nginx` | `true` | Cài đặt NGINX Ingress Controller. |
| `k8s_addons.cert_manager` | `false` | Cài đặt Cert-Manager quản lý chứng chỉ TLS tự động. |
| `k8s_addons.metallb` | `false` | Cài đặt MetalLB cung cấp dịch vụ `LoadBalancer` cho hạ tầng Bare-Metal. |
| `k8s_addons.longhorn` | `false` | Cài đặt Longhorn Distributed Block Storage (tự động cài `open-iscsi` trên Worker). |
| `k8s_metallb_ip_range` | `"192.168.1.240-192.168.1.250"` | Dải IP LAN cấp cho MetalLB `IPAddressPool`. |

---

## 4. Ví dụ sử dụng (Example Playbook)

```yaml
---
- name: Deploy Kubernetes Cluster
  hosts: k8s_cluster
  become: true
  vars:
    k8s_version: "1.37"
    k8s_patch_version: "1.37.4-1.1"
    k8s_cni_plugin: "cilium"
    k8s_addons:
      metrics_server: true
      metallb: true
      ingress_nginx: true
      cert_manager: true
      longhorn: false
    k8s_metallb_ip_range: "192.168.1.240-192.168.1.250"

  roles:
    - role: kubernetes
```

---

## 5. Danh sách Tags hỗ trợ

Bạn có thể sử dụng tham số `--tags` để chạy từng phân hệ độc lập khi bảo trì hoặc mở rộng cụm:

| Tag | Phạm vi thực thi |
| :--- | :--- |
| `common` | Chuẩn bị OS, sysctl, containerd và cài đặt gói Kubernetes trên toàn bộ node. |
| `os` | Chỉ cấu hình repository và gói phụ thuộc hệ điều hành. |
| `system` | Chỉ cấu hình tắt swap, kernel modules, sysctl và firewall. |
| `containerd` | Chỉ cài đặt và cấu hình `containerd`. |
| `packages` | Chỉ cài đặt và khóa phiên bản `kubelet`, `kubeadm`, `kubectl`. |
| `control_plane` | Khởi tạo cluster, cấu hình `kubeconfig`, cài CNI và join Master phụ. |
| `cni` | Chỉ cài đặt hoặc cập nhật plugin mạng CNI. |
| `worker` | Nối các Worker node mới vào cụm và gắn nhãn role. |
| `addons` | Triển khai toàn bộ các Addons được bật trong `k8s_addons`. |
| `verify` | Kiểm tra trạng thái Ready của toàn bộ Node và System Pods. |

**Ví dụ chạy theo tag:**

```bash
# Thêm worker node mới vào cụm đã chạy sẵn
ansible-playbook playbooks/site.yml --limit k8s-worker-04 --tags common,worker

# Chỉ triển khai bổ sung Addons
ansible-playbook playbooks/site.yml --tags addons

# Kiểm tra lại sức khỏe toàn bộ cụm
ansible-playbook playbooks/site.yml --tags verify

# Xóa sạch cụm cũ khi cần cài lại từ đầu (có bước hỏi xác nhận 'yes')
ansible-playbook playbooks/reset.yml

# Nâng cấp phiên bản Kubernetes không gián đoạn dịch vụ
ansible-playbook playbooks/upgrade.yml -e "k8s_target_minor=1.37 k8s_target_patch=1.37.5-1.1"

# Cách sử dụng khi cần khôi phục dữ liệu
ansible-playbook playbooks/restore_etcd.yml -e "local_snapshot_path=./backups/etcd/etcd-snapshot-20261212T020000.db"


```
