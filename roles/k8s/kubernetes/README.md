# Ansible Role: `kubernetes`

Ansible Role triển khai cụm **Kubernetes** chuẩn production sử dụng `kubeadm` và `containerd 2.x`. Hỗ trợ tự động chuẩn bị hệ điều hành, khởi tạo Single-Master hoặc High-Availability (Multi-Master) kèm **API Load Balancer (HAProxy TCP passthrough + Keepalived VIP)**, cài đặt mạng CNI (Cilium, Calico, Flannel) và các cấu hình nền tảng cần thiết.

---

## 1. Yêu cầu hệ thống (Requirements)

### Máy điều khiển (Ansible Control Node)
* **Ansible Core:** `>= 2.16`
* **Python:** `>= 3.10`
* **Ansible Collections bắt buộc:**
  * `ansible.posix` (`>= 1.5.4`)
  * `community.general` (`>= 9.0.0`)
  * `kubernetes.core` (dùng cho CNI/etcd backup manifest)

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
* **Node API Load Balancer (khi `k8s_api_lb_enabled: true`):**
  * Tối thiểu **2 node** trong group `k8s_loadbalancers`, có thể là node LB chuyên dụng hoặc **co-located trên `k8s_masters`** (không được chứa worker node).
  * Khi LB co-located trên control plane, **bắt buộc** `k8s_control_plane_endpoint_port` khác `k8s_api_lb_backend_port` (ví dụ frontend `8443`, backend kube-apiserver `6443`) để tránh xung đột port.
  * Cùng L2 segment với VIP (VRRP multicast) hoặc cấu hình `k8s_api_lb_unicast_peers`
  * Mở port endpoint/tcp (ví dụ `8443`), `6443/tcp` (nếu LB chuyên dụng) và VRRP (`112/udp`) giữa các node LB

---

## 2. Cấu trúc Inventory bắt buộc

Role tự động phân luồng tác vụ dựa trên các group inventory sau:

* `k8s_masters`: Danh sách các node Control Plane (node đầu tiên thực hiện `kubeadm init` và cài CNI/Addons).
* `k8s_workers`: Danh sách các Worker node.
* `k8s_loadbalancers`: (Tùy chọn, bắt buộc khi `k8s_api_lb_enabled: true` và `k8s_api_lb_mode: haproxy_keepalived`) Các node chạy HAProxy + Keepalived.
* `k8s_cluster`: parent group chứa `k8s_masters` và `k8s_workers`.

```ini
[k8s_masters]
k8s-cp-01 ansible_host=10.0.1.21
k8s-cp-02 ansible_host=10.0.1.22
k8s-cp-03 ansible_host=10.0.1.23

[k8s_workers]
k8s-w-01 ansible_host=10.0.1.31
k8s-w-02 ansible_host=10.0.1.32

[k8s_loadbalancers]
k8s-lb-01 ansible_host=10.0.1.20
k8s-lb-02 ansible_host=10.0.1.24

[k8s_cluster:children]
k8s_masters
k8s_workers
```

> **Lưu ý:** Playbook phải chứa cả `k8s_loadbalancers`, ví dụ `hosts: k8s_cluster:k8s_loadbalancers`.
> Nếu dùng Load Balancer ngoài (AWS NLB, F5, ...): đặt `k8s_api_lb_enabled: false`,
> `k8s_api_lb_mode: external`, và trỏ `k8s_control_plane_endpoint` về endpoint của LB ngoài.

---

## 3. Kiến trúc API Load Balancer (HA Control Plane)

```
kubectl / kubelet / worker / client
              |
              v
   k8s_control_plane_endpoint (VIP hoặc DNS -> VIP)
              |
        [Keepalived VRRP VIP]
        /                    \
   k8s-lb-01                k8s-lb-02
   HAProxy :6443            HAProxy :6443
   TCP passthrough          TCP passthrough
   TLS health check         TLS health check
        \                    /
   k8s-cp-01:6443  k8s-cp-02:6443  k8s-cp-03:6443
```

* **HAProxy** chạy `mode tcp` (TLS passthrough) để giữ nguyên client certificate/mTLS của Kubernetes API; health check backend bằng `tcp-check connect ... ssl` trên port 6443.
* **Keepalived** giữ VIP, script `/usr/local/bin/k8s-api-lb-healthcheck.sh` gọi `https://127.0.0.1:6443/healthz` qua HAProxy nội bộ; lỗi health check làm giảm priority và chuyển VIP sang node standby.
* **HA control plane:** `kubeadm init --control-plane-endpoint=<endpoint>:<port>` và `--apiserver-cert-extra-sans` tự động gồm endpoint + VIP; các control plane phụ join qua LB.
* **Single-master:** để `k8s_api_lb_enabled: false`, `k8s_control_plane_endpoint: ""` như cũ.

---

## 4. Biến cấu hình (Role Variables)

Toàn bộ giá trị mặc định được định nghĩa trong `defaults/main.yml`.

### Cấu hình lõi & Container Runtime

| Tên biến | Mặc định | Mô tả |
| :--- | :--- | :--- |
| `k8s_version` | `"1.37"` | Phiên bản Minor của Kubernetes (cấu hình repository). |
| `k8s_patch_version` | `"1.37.4-1.1"` | Phiên bản gói chi tiết cho `kubelet`, `kubeadm`, `kubectl`. |
| `k8s_cluster_name` | `"k8s-cluster"` | Tên định danh của cụm Kubernetes. |
| `k8s_pod_subnet` | `"10.244.0.0/16"` | Dải mạng CIDR cấp phát cho Pod. |
| `k8s_service_subnet` | `"10.96.0.0/12"` | Dải mạng CIDR cấp phát cho Kubernetes Service. |
| `k8s_control_plane_endpoint` | `""` | Hostname/IP (không kèm port) của API Load Balancer. Bắt buộc khi HA hoặc bật API LB. |
| `k8s_control_plane_endpoint_port` | `6443` | Port API server/LB. |
| `k8s_apiserver_cert_extra_sans` | `{{ cert_extra_sans \| default([]) }}` | Danh sách SAN bổ sung cho kube-apiserver certificate. |
| `k8s_systemd_cgroup` | `true` | Bật `SystemdCgroup = true` trong cấu hình `containerd`. |
| `k8s_selinux_state` | `"permissive"` | SELinux state trên RedHat family. |
| `k8s_kubeconfig_distribute_user` | `false` | Copy `admin.conf` sang user non-root (`~/.kube/config`). |

### API Load Balancer (HAProxy + Keepalived)

| Tên biến | Mặc định | Mô tả |
| :--- | :--- | :--- |
| `k8s_api_lb_enabled` | `false` | Bật/tắt quản lý API LB bởi role. |
| `k8s_api_lb_mode` | `"haproxy_keepalived"` | `haproxy_keepalived` hoặc `external`. |
| `k8s_api_lb_group` | `"k8s_loadbalancers"` | Group node LB (>= 2 node); được phép co-located trên `k8s_masters`. |
| `k8s_api_lb_vip` | `""` | VIP IPv4 không kèm prefix (ví dụ `10.0.1.20`). |
| `k8s_api_lb_vip_prefixlen` | `24` | Prefix length cho VIP trong Keepalived. |
| `k8s_api_lb_backend_port` | `6443` | Port kube-apiserver trên control plane (backend HAProxy). |
| `k8s_api_lb_interface` | interface cùng subnet với VIP (fallback `default_ipv4`) | Interface gắn VIP/VRRP. |
| `k8s_api_lb_router_id` | `{{ inventory_hostname }}` | `router_id` trong `global_defs`. |
| `k8s_api_lb_vrrp_instance_name` | `"VI_K8S_API"` | Tên block `vrrp_instance`. |
| `k8s_api_lb_vrrp_virtual_router_id` | `61` | VRRP VRID (1–255, không trùng instance khác). |
| `k8s_api_lb_vrrp_auth_pass` | `{{ vault_k8s_api_lb_vrrp_auth_pass \| default('') }}` | Password VRRP (vault, tối đa 8 ký tự). |
| `k8s_api_lb_priority_base` / `k8s_api_lb_priority` | `110` / tự tính | Priority Keepalived theo thứ tự node trong group. |
| `k8s_api_lb_state` | node đầu `MASTER`, còn lại `BACKUP` | Trạng thái VRRP ban đầu. |
| `k8s_api_lb_nopreempt` | `false` | Bật `nopreempt`. |
| `k8s_api_lb_unicast_peers` | `[]` | Danh sách IP peer khi dùng VRRP unicast. |
| `k8s_api_lb_balance_algorithm` | `"roundrobin"` | Thuật toán HAProxy backend. |
| `k8s_api_lb_backend_check_interval` | `3` | Chu kỳ health check backend (giây). |
| `k8s_api_lb_healthcheck_*` | `enabled: true`, `interval: 2`, `weight: -40` | Cấu hình script health check Keepalived. |

### Mạng CNI & Hệ thống

| Tên biến | Mặc định | Mô tả |
| :--- | :--- | :--- |
| `k8s_cni_plugin` | `"flannel"` | Plugin mạng CNI (`cilium`, `calico`, `flannel`). |
| `k8s_cilium_version` | `"1.20.5"` | Phiên bản Cilium CNI. |
| `k8s_calico_version` | `"v3.33.0"` | Phiên bản Calico CNI. |
| `k8s_calico_ip_autodetect` | `""` | `IP_AUTODETECTION_METHOD` cho Calico (rỗng = tự dò). |
| `k8s_disable_swap` | `true` | Tắt Swap và comment dòng swap trong `/etc/fstab`. |
| `k8s_disable_firewall` | `true` | Dừng và vô hiệu hóa `ufw`/`firewalld`. |
| `k8s_kernel_modules` | `['overlay', 'br_netfilter']` | Kernel modules nạp khi boot. |
| `k8s_sysctl_params` | *(dict)* | Tham số sysctl cho Kubernetes networking. |

### Cluster Addons & Backup

| Tên biến | Mặc định | Mô tả |
| :--- | :--- | :--- |
| `k8s_addons.metrics_server` | `false` | Chưa implement — bật sẽ fail fast ở preflight. |
| `k8s_addons.ingress_nginx` | `false` | Chưa implement — bật sẽ fail fast ở preflight. |
| `k8s_addons.cert_manager` | `false` | Chưa implement — bật sẽ fail fast ở preflight. |
| `k8s_addons.metallb` | `false` | Chưa implement — bật sẽ fail fast ở preflight. |
| `k8s_addons.longhorn` | `false` | Chưa implement — bật sẽ fail fast ở preflight. |
| `k8s_addons.etcd_backup` | `false` | Bật CronJob backup etcd lên S3/MinIO. |
| `k8s_etcd_s3_access_key` | `{{ vault_k8s_etcd_s3_access_key }}` | Vault secret. |
| `k8s_etcd_s3_secret_key` | `{{ vault_k8s_etcd_s3_secret_key }}` | Vault secret. |
| `k8s_etcd_s3_bucket` | `"k8s-etcd-backups"` | Bucket đích. |
| `k8s_etcd_s3_endpoint` | `"https://amazonaws.com"` | Endpoint S3/MinIO. |

### Biến Vault cần khai báo (khi dùng tính năng tương ứng)

```yaml
# inventories/<env>/group_vars/vault.yml (mã hóa bằng ansible-vault)
vault_k8s_api_lb_vrrp_auth_pass: "VrrpK8s!"   # tối đa 8 ký tự
vault_k8s_etcd_s3_access_key: "..."           # khi bật etcd_backup
vault_k8s_etcd_s3_secret_key: "..."           # khi bật etcd_backup
```

---

## 5. Ví dụ sử dụng (HA Control Plane + API LB)

```yaml
---
- name: Deploy Production Kubernetes Cluster with API LB
  hosts: k8s_cluster:k8s_loadbalancers
  become: true
  gather_facts: true

  vars:
    k8s_version: "1.37"
    k8s_patch_version: "1.37.4-1.1"
    k8s_pod_subnet: "10.244.0.0/16"
    k8s_service_subnet: "10.96.0.0/12"
    k8s_cni_plugin: "calico"

    # Endpoint = VIP của API LB (hoặc DNS trỏ về VIP)
    k8s_control_plane_endpoint: "10.0.1.20"
    k8s_control_plane_endpoint_port: 6443

    k8s_api_lb_enabled: true
    k8s_api_lb_mode: "haproxy_keepalived"
    k8s_api_lb_group: "k8s_loadbalancers"
    k8s_api_lb_vip: "10.0.1.20"
    k8s_api_lb_vip_prefixlen: 24

  roles:
    - role: kubernetes
```

---

## 6. Danh sách Tags hỗ trợ

| Tag | Phạm vi thực thi |
| :--- | :--- |
| `always` / `preflight` | Validate biến, endpoint HA, cấu hình API LB, vault, addons. |
| `common` | Chuẩn bị OS, sysctl, containerd và cài đặt gói Kubernetes. |
| `os` | Chỉ cấu hình repository và gói phụ thuộc hệ điều hành. |
| `system` | Tắt swap, kernel modules, sysctl và firewall. |
| `containerd` | Cài đặt và cấu hình `containerd`. |
| `packages` | Cài đặt và khóa phiên bản `kubelet`, `kubeadm`, `kubectl`. |
| `loadbalancer` / `k8s_api_lb` | Cài đặt, cấu hình HAProxy + Keepalived và service trên node LB. |
| `control_plane` | Khởi tạo cluster, kubeconfig, CNI và join Master phụ. |
| `cni` | Cài đặt/cập nhật plugin mạng CNI. |
| `worker` | Join Worker node mới vào cụm và gắn nhãn role. |
| `addons` | Triển khai các Addons được bật trong `k8s_addons`. |
| `verify` | Kiểm tra Node Ready, CoreDNS và API `/healthz` qua endpoint/LB. |

**Ví dụ chạy theo tag:**

```bash
# Cấu hình lại riêng API LB
ansible-playbook -i inventories/production/hosts playbooks/kubernetes_setup.yml \
  --tags loadbalancer

# Kiểm tra sức khỏe cụm và API qua LB
ansible-playbook -i inventories/production/hosts playbooks/kubernetes_setup.yml \
  --tags verify

# Dry-run toàn bộ
ansible-playbook -i inventories/production/hosts playbooks/kubernetes_setup.yml \
  --check --diff --vault-password-file .vault_pass
```

---

## 7. Ghi chú & [MISSING] cần xác nhận trước production

* `[MISSING]` Phiên bản Kubernetes/containerd/Flannel/etcd-backup image khả dụng trên mirror nội bộ; các URL repo đã chuẩn hóa `pkgs.k8s.io`/Docker CE nhưng cần xác nhận truy cập mạng.
* `[MISSING]` VIP, subnet/prefixlen và interface VRRP thực tế của môi trường production (không có trong inventory hiện tại).
* `[MISSING]` Inventory production chưa có group `k8s_loadbalancers` với >= 2 node. Staging đã khai báo `k8s_loadbalancers` **co-located trên `k8s-master-1`/`k8s-master-2`**, VIP `192.168.56.10`, endpoint `192.168.56.10:8443` (backend kube-apiserver `6443`).
* `[MISSING]` Khai báo `vault_k8s_api_lb_vrrp_auth_pass` (tối đa 8 ký tự) trong `inventories/<env>/group_vars/vault.yml`; playbook staging đang fallback `ChangeMe` cho lab.
* `[MISSING]` Endpoint S3/MinIO, bucket và credentials cho etcd backup (khai báo qua Vault).
* `[MISSING]` Giá trị `k8s_calico_ip_autodetect` phù hợp NIC production (mặc định để Calico tự dò).
* `[MISSING]` Chính sách firewall/SELinux: role mặc định tắt firewall (`k8s_disable_firewall: true`) và SELinux permissive; nếu bật firewall cần tự mở port K8s/LB (6443/tcp, 2379-2380/tcp, 10250/tcp, VRRP 112/udp...).
* Các addon `metrics_server`, `ingress_nginx`, `cert_manager`, `metallb`, `longhorn` hiện **chưa được implement** (file task rỗng) và sẽ fail fast ở preflight nếu bật.
* Biến cũ trong `inventories/*/group_vars/k8s_cluster.yml` (`control_plane_endpoint`, `cni`, `kubernetes_version`...) **không được role hiện tại sử dụng** — cần migration sang `k8s_*`.
