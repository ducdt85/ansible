Đã rà soát và nâng cấp trực tiếp role `roles/kubernetes/` trong working tree (chưa `git commit`/`git push`, không sửa file ngoài role). Kết quả kiểm tra tĩnh: YAML parse 0 lỗi, Jinja parse 0 lỗi, `ansible-playbook --syntax-check` pass, template LB/etcd render đúng; `ansible-lint --offline` chỉ còn rule `var-naming[no-role-prefix]` do namespace biến `k8s_*` có sẵn (không phát sinh lỗi yaml/syntax/khác).

1\. Tóm tắt hiện trạng role & lỗ hổng production
------------------------------------------------

-   Role có sẵn luồng `common → control_plane → worker → addons → verify`, hỗ trợ Debian/Ubuntu và RedHat family, CNI Calico/Cilium/Flannel, `kubeadm` + `containerd`.
-   **Chưa có API Load Balancer cho control plane HA**: chỉ có biến `k8s_control_plane_endpoint` mô tả bằng comment, không có task/template HAProxy/Keepalived, không kiểm tra endpoint khi chạy multi-master.
-   **Không có SAN/TLS verification rõ ràng**: không truyền `--apiserver-cert-extra-sans`, không xác thực chứng chỉ API qua endpoint LB.
-   **Luồng join không idempotent/khó chạy tách rời**:
    -   `init.yml` tạo join token và `upload-certs` **mỗi lần chạy** dù cluster đã init (mutate etcd, rotate cert key), rồi lưu token/cert-key dạng fact.
    -   `join.yml` phụ thuộc `hostvars[first_master]` fact, dễ fail khi chạy `--limit`, chạy lại riêng lẻ hoặc nhiều run.
    -   Token/cert-key không có `no_log`.
-   **Label worker không idempotent chắc chắn**: `changed_when "'labeled' in stdout"` sai với output `"not labeled"` và `kubectl label --overwrite`.
-   **Package kubelet notify restart trước khi join** → dễ fail vì chưa có `/etc/kubernetes/kubelet.conf`.
-   **Lỗi cấu hình repo/URL trên RedHat và Cilium**:
    -   `os_redhat.yml`: `baseurl: https://docker.com`, `https://k8s.io{{ k8s_version }}/rpm/`; `exclude` loại chính kubelet/kubeadm/kubectl.
    -   `cni_cilium_url` bị hỏng: `https://github.com{{ 'amd64' ... }}.tar.gz`.
-   **CNI chưa idempotent hoàn toàn**: `kubectl set env ... changed_when: true` luôn changed; `kubectl apply` bằng `command`.
-   **Etcd backup**: secret mặc định hardcode `YOUR_ACCESS_KEY`/`YOUR_SECRET_KEY`, ghi secret ra `/tmp/etcd-backup-cronjob.yaml`, dùng `kubectl apply` command; image `alpine/k8s:1.31.2` lệch phiên bản K8s.
-   **Addons placeholder rỗng**: `metrics_server.yml`, `nginx_ingress.yml`, `cert_manager.yml`, `metallb.yml`, `longhorn.yml` rỗng nhưng README mô tả như đã hỗ trợ → bật flag sẽ silent no-op.
-   **Kubeconfig**: mặc định copy `admin.conf` sang user non-root (`/home/{{ ansible_user }}/.kube/config`) — rủi ro bảo mật production.
-   **Firewall**: `k8s_disable_firewall: true` mặc định, không có task mở port K8s/LB/VRRP nếu để `false`.
-   **Biến inventory/playbook lệch tên**: `inventories/*/group_vars/k8s_cluster.yml` dùng `control_plane_endpoint`, `cni`, `kubernetes_version`, `cert_extra_sans` cũ; playbook `kubernetes_setup.yml` hardcode `k8s_control_plane_endpoint: ""` và chỉ chạy trên `k8s_cluster`.
-   **`ansible-lint`**: các biến/register dùng prefix `k8s_` trong role tên `kubernetes` vi phạm `var-naming[no-role-prefix]` (tồn tại từ trước).

2\. Bảng ma trận điểm thiếu / rủi ro
------------------------------------

| File/Biến | Vấn đề | Mức độ | Đề xuất / Trạng thái |
| --- | --- | --- | --- |
| `defaults/main.yml` | Không có cấu hình API LB, port endpoint, SAN, vault refs | Cao | **Đã bổ sung** `k8s_api_lb_*`, `k8s_control_plane_endpoint_port`, `k8s_apiserver_cert_extra_sans`, vault cho VRRP/etcd |
| `tasks/control_plane/init.yml` | Không truyền `--apiserver-cert-extra-sans`; tạo token/cert key mỗi lần chạy; lưu secret fact | Cao | **Đã sửa**: SAN gồm endpoint/VIP/extra; bỏ tạo token/upload-certs khỏi init |
| `tasks/control_plane/join.yml` | Phụ thuộc fact hostvars; secret trong command không `no_log` | Cao | **Đã sửa**: delegate tạo token/uploads certs ngay lúc join, TTL 15m, `no_log`, chỉ chạy khi node chưa join |
| `tasks/worker/join.yml` | Cùng lỗi fact/token; label `changed_when` sai; kubectl không chỉ định kubeconfig | Cao | **Đã sửa**: delegate token, `no_log`, check label trước khi label, `--kubeconfig=/etc/kubernetes/admin.conf` |
| `tasks/main.yml` | Không có bước preflight; không hỗ trợ node LB ngoài `k8s_cluster` | Cao | **Đã sửa**: thêm `preflight.yml`, include LB theo `k8s_api_lb_group`, tags rõ ràng |
| `tasks/preflight.yml` (mới) | Thiếu validate HA endpoint/VIP/group/vault/addons | Cao | **Đã thêm** assert fail-fast |
| `tasks/loadbalancer/*` (mới) | Chưa có HAProxy/Keepalived cho API 6443 | Cao | **Đã thêm** module LB: install/configure/service + template + healthcheck |
| `templates/k8s-api-haproxy.cfg.j2` | Không có TLS passthrough + health check backend | Cao | **Đã thêm**: `mode tcp`, `tcp-check connect ... ssl`, backend là `k8s_masters:6443` |
| `templates/k8s-api-keepalived.conf.j2` | Không có VIP/failover cho API | Cao | **Đã thêm**: VRRP VIP, priority giảm dần, `track_script`, hỗ trợ unicast/nopreempt |
| `templates/k8s-api-lb-healthcheck.sh.j2` | Không có health check end-to-end | Cao | **Đã thêm**: `curl https://127.0.0.1:6443/healthz` |
| `tasks/control_plane/join.yml` + `init.yml` | Không đảm bảo API qua LB sẵn sàng trước CNI/join | Trung bình | **Đã thêm** wait `/healthz` qua endpoint trong `cni.yml`, retry 30×2s |
| `tasks/verify.yml` | Không kiểm tra API qua LB / TLS SAN | Cao | **Đã thêm**: curl với `--cacert /etc/kubernetes/pki/ca.crt` tới endpoint/LB, validate hostname/IP SAN |
| `tasks/common/kubernetes.yml` | Restart kubelet handler trước join | Cao | **Đã sửa**: bỏ notify restart; kubeadm join/host tự start kubelet |
| `tasks/common/os_redhat.yml` | URL repo Docker/K8s sai; exclude sai; SELinux cố định permissive | Cao | **Đã sửa** URL `download.docker.com` và `pkgs.k8s.io`, bỏ exclude, thêm biến `k8s_selinux_state`, gói `container-selinux` |
| `defaults/main.yml` `cni_cilium_url` | URL hỏng, không tải được CLI | Cao | **Đã sửa** URL GitHub release `cilium-linux-amd64/arm64.tar.gz` |
| `tasks/control_plane/cni.yml` | `kubectl set env` luôn changed; dùng command để apply manifest | Trung bình | **Đã sửa**: dùng `kubernetes.core.k8s`, so sánh `IP_AUTODETECTION_METHOD` trước khi set |
| `defaults/main.yml` `k8s_calico_ip_autodetect` | Hardcode `cidr=192.168.121.0/24` (lab Vagrant) | Trung bình | Đổi mặc định `""` (Calico tự dò) — **cần xác nhận NIC production [MISSING]** |
| `defaults/main.yml` `cni_flannel_url` | Dùng `latest`, không deterministic | Trung bình | Giữ tạm, đánh dấu **[MISSING]** pin version |
| `defaults/main.yml` `k8s_containerd_version` | Chưa được dùng để pin package | Trung bình | Đánh dấu **[MISSING]** trong defaults/README |
| `tasks/addons/etcd_backup.yml` | Secret hardcode, file `/tmp` chứa secret, command apply | Cao | **Đã sửa**: template + `kubernetes.core.k8s` `apply: true`, `no_log`, secret từ vault, thêm `concurrencyPolicy: Forbid` |
| `tasks/addons/*` rỗng | Bật addon sẽ no-op âm thầm | Cao | **Đã thêm** assert fail-fast ở preflight |
| `tasks/control_plane/kubeconfig.yml` | Copy `admin.conf` cho user non-root mặc định | Cao | **Đã sửa**: thêm `k8s_kubeconfig_distribute_user: false` |
| `tasks/common/system.yml` | Tắt firewall mặc định; không mở port K8s/LB/VRRP | Trung bình | Giữ tương thích, ghi rõ checklist mở port nếu `k8s_disable_firewall: false` |
| `defaults/main.yml` `k8s_etcd_backup_image`, `k8s_etcd_s3_endpoint` | Image lệch K8s version, endpoint placeholder | Trung bình | Đánh dấu **[MISSING]**, yêu cầu truyền biến môi trường |
| `inventories/*/group_vars/k8s_cluster.yml` | Dùng biến cũ không còn hiệu lực | Cao | **Ngoài phạm vi role** — cần migrate sang `k8s_*` |
| `playbooks/kubernetes_setup.yml` | `hosts: k8s_cluster`, `k8s_control_plane_endpoint: ""` | Cao | **Ngoài phạm vi role** — cần thêm `k8s_loadbalancers` vào hosts và set endpoint/LB vars |
| Inventory production/staging | Chưa có group `k8s_loadbalancers` ≥ 2 node chuyên dụng | Cao | **[MISSING]** cần bổ sung inventory |
| `ansible-lint` | `var-naming[no-role-prefix]` với prefix `k8s_` | Thấp | Cấu hình `.ansible-lint` skip rule hoặc đổi tên đồng bộ toàn repo (không đổi trong phạm vi role để tránh breaking playbook) |

3\. Thiết kế kiến trúc API Load Balancer + luồng tasks/handlers mới
-------------------------------------------------------------------

### Kiến trúc

```
kubectl / kubelet / worker / client
               │  https://<k8s_control_plane_endpoint>:6443
               ▼
        Keepalived VRRP VIP (k8s_api_lb_vip)
         /\
   k8s-lb-01                          k8s-lb-02
   HAProxy :6443 (mode tcp)           HAProxy :6443 (mode tcp)
   TLS passthrough                    TLS passthrough
   TLS handshake health check         TLS handshake health check
   curl localhost:6443/healthz        curl localhost:6443/healthz
         \                              /
   k8s-cp-01:6443   k8s-cp-02:6443   k8s-cp-03:6443

```

-   **HAProxy**: `mode tcp` để giữ nguyên TLS/client certificate cho Kubernetes API; backend là `hostvars[master].ansible_host:6443`; health check `tcp-check connect port 6443 ssl verify none` (TLS handshake tới apiserver); `balance roundrobin`; timeout/retry cấu hình qua biến.
-   **Keepalived**:
    -   VIP trên interface cấu hình (`k8s_api_lb_interface`), `virtual_router_id` 61, VRRP PASS từ vault (tối đa 8 ký tự).
    -   Node đầu trong `k8s_api_lb_group` là `MASTER` priority 110, các node sau 109/108... (tính theo thứ tự inventory, cho phép override `k8s_api_lb_priority`).
    -   `vrrp_script` gọi `/usr/local/bin/k8s-api-lb-healthcheck.sh`: `curl -skf https://127.0.0.1:6443/healthz`; khi fail weight `-40` làm giảm priority → VIP chuyển sang node standby khỏe mạnh.
    -   Hỗ trợ `k8s_api_lb_unicast_peers`, `k8s_api_lb_nopreempt` cho môi trường cloud/restricted network.
-   **TLS/SAN**:
    -   `kubeadm init --control-plane-endpoint=<endpoint>:<port> --apiserver-cert-extra-sans=<extra>`; SAN tự động gồm endpoint, VIP (khi bật LB nội bộ) và `k8s_apiserver_cert_extra_sans` (tương thích biến `cert_extra_sans` cũ).
    -   `verify.yml` gọi `curl --cacert /etc/kubernetes/pki/ca.crt https://<endpoint>:<port>/healthz` để kiểm tra cả chain CA, hostname/IP SAN và healthz qua LB.
-   **External LB**: `k8s_api_lb_enabled: false` + `k8s_api_lb_mode: external`; role chỉ validate endpoint và SAN/verify.
-   **Ràng buộc an toàn**: preflight bắt buộc LB group ≥ 2 node, không trùng `k8s_cluster` (tránh xung đột port 6443 với kube-apiserver nếu cố đặt HAProxy lên control plane node).

### Luồng tasks/handlers mới

```
preflight.yml (always)
  ├─ validate groups/vars/endpoint/HA/VIP/vault/addons/etcd creds
common/main.yml (chỉ k8s_masters + k8s_workers)
  └─ OS, sysctl, containerd (notify Restart containerd), kubeadm/kubelet (không restart kubelet)
loadbalancer/main.yml (k8s_api_lb_enabled && node trong k8s_api_lb_group)
  ├─ install.yml   : haproxy, keepalived, curl; SELinux seport 6443
  ├─ configure.yml : sysctl ip_nonlocal_bind; render HAProxy config (validate haproxy -c)
  │                  render healthcheck script; render Keepalived config (validate keepalived -t, no_log)
  │                  notify -> Reload haproxy / Reload keepalived
  └─ service.yml   : enable + start haproxy, keepalived
control_plane/main.yml (k8s_masters)
  ├─ init.yml      : kubeadm init (chỉ khi chưa có admin.conf) + SAN
  ├─ kubeconfig.yml: /root/.kube/config (user config tùy flag, mặc định tắt)
  ├─ cni.yml       : wait API /healthz qua LB → deploy CNI (k8s module) → wait node Ready
  ├─ join.yml      : node phụ: delegate tạo token + upload certs ngay lúc join (no_log) → kubeadm join --control-plane
  └─ kubeconfig.yml (cho control plane phụ)
worker/main.yml (k8s_workers)
  └─ join.yml      : delegate token (no_log) → kubeadm join → wait Ready → check label → label nếu thiếu
addons/main.yml    : etcd_backup dùng template + kubernetes.core.k8s (no_log)
verify.yml         : wait nodes/CoreDNS → curl API /healthz với CA (kiểm tra TLS/SAN) → summary

```

4\. Diff/code đã áp dụng trong `roles/kubernetes/`
--------------------------------------------------

Toàn bộ thay đổi nằm trong working tree; xem patch đầy đủ bằng:

```
git diff -- roles/kubernetes

```

Danh sách file:

-   **Mới**: `tasks/preflight.yml`, `tasks/loadbalancer/{main,install,configure,service}.yml`, `templates/{k8s-api-haproxy.cfg.j2,k8s-api-keepalived.conf.j2,k8s-api-lb-healthcheck.sh.j2,etcd-backup-cronjob.yaml.j2}`.
-   **Sửa**: `defaults/main.yml`, `handlers/main.yml`, `tasks/main.yml`, `tasks/common/{main,system,containerd,kubernetes,os_debian,os_redhat}.yml`, `tasks/control_plane/{init,join,kubeconfig,cni}.yml`, `tasks/worker/join.yml`, `tasks/addons/{main,etcd_backup}.yml`, `tasks/verify.yml`, `README.md`, `STRUCTURE.md`.

### 4.1. `defaults/main.yml` — bổ sung chính

```
k8s_control_plane_endpoint: ""
k8s_control_plane_endpoint_port: 6443
k8s_apiserver_cert_extra_sans: "{{ cert_extra_sans | default([]) }}"

k8s_api_lb_enabled: false
k8s_api_lb_mode: "haproxy_keepalived"   # haproxy_keepalived | external
k8s_api_lb_group: "k8s_loadbalancers"
k8s_api_lb_vip: ""
k8s_api_lb_vip_prefixlen: 24
k8s_api_lb_interface: "{{ ansible_facts['default_ipv4']['interface'] }}"
k8s_api_lb_router_id: "{{ inventory_hostname }}"
k8s_api_lb_vrrp_instance_name: "VI_K8S_API"
k8s_api_lb_vrrp_virtual_router_id: 61
k8s_api_lb_vrrp_auth_pass: >-
  {{ vault_k8s_api_lb_vrrp_auth_pass | default('') }}
k8s_api_lb_priority_base: 110
_k8s_api_lb_node_index: >-
  {{ groups[k8s_api_lb_group].index(inventory_hostname) }}
k8s_api_lb_priority: >-
  {{ (k8s_api_lb_priority_base | int) - (_k8s_api_lb_node_index | int) }}
k8s_api_lb_state: >-
  {{
    'MASTER'
    if inventory_hostname == (groups[k8s_api_lb_group] | first)
    else 'BACKUP'
  }}
k8s_api_lb_advert_int: 1
k8s_api_lb_nopreempt: false
k8s_api_lb_unicast_peers: []
k8s_api_lb_unicast_src_ip: >-
  {{
    ansible_facts[k8s_api_lb_interface]['ipv4']['address']
    | default(ansible_facts['default_ipv4']['address'])
  }}

k8s_api_lb_maxconn: 20000
k8s_api_lb_balance_algorithm: "roundrobin"
k8s_api_lb_backend_check_interval: 3
k8s_api_lb_backend_check_rise: 2
k8s_api_lb_backend_check_fall: 3
k8s_api_lb_timeout_connect: "5s"
k8s_api_lb_timeout_client: "50s"
k8s_api_lb_timeout_server: "50s"
k8s_api_lb_timeout_check: "5s"
k8s_api_lb_healthcheck_enabled: true
k8s_api_lb_healthcheck_path: "/healthz"
k8s_api_lb_healthcheck_interval: 2
k8s_api_lb_healthcheck_timeout: 2
k8s_api_lb_healthcheck_fall: 3
k8s_api_lb_healthcheck_rise: 2
k8s_api_lb_healthcheck_weight: -40
k8s_api_lb_healthcheck_script_path: "/usr/local/bin/k8s-api-lb-healthcheck.sh"

_k8s_control_plane_endpoint_address: >-
  {{ k8s_control_plane_endpoint }}:{{ k8s_control_plane_endpoint_port }}
_k8s_apiserver_extra_sans: >-
  {{
    (
      (k8s_apiserver_cert_extra_sans | default([]) | list)
      + ([k8s_control_plane_endpoint] if k8s_control_plane_endpoint | length > 0 else [])
      + ([k8s_api_lb_vip] if (
          k8s_api_lb_enabled | bool
          and k8s_api_lb_mode == 'haproxy_keepalived'
          and k8s_api_lb_vip | length > 0
        ) else [])
    ) | unique
  }}
_k8s_verify_api_endpoint: >-
  {{
    _k8s_control_plane_endpoint_address
    if k8s_control_plane_endpoint | length > 0
    else (
      ansible_facts['default_ipv4']['address']
      ~ ':' ~ k8s_control_plane_endpoint_port
    )
  }}

```

Các sửa đổi khác trong defaults:

-   `k8s_kubeconfig_root_path: "/root/.kube/config"`, `k8s_kubeconfig_distribute_user: false`.
-   `k8s_selinux_state: "permissive"`, `k8s_calico_ip_autodetect: ""`.
-   Fix `cni_cilium_url`:

    ```
    cni_cilium_url: >-
      https://github.com/cilium/cilium-cli/releases/latest/download/cilium-linux-{{
      'amd64' if ansible_facts['architecture'] == 'x86_64' else 'arm64' }}.tar.gz

    ```

-   Secrets từ vault:

    ```
    k8s_etcd_s3_access_key: "{{ vault_k8s_etcd_s3_access_key | default('') }}"
    k8s_etcd_s3_secret_key: "{{ vault_k8s_etcd_s3_secret_key | default('') }}"
    k8s_etcd_backup_image: "alpine/k8s:1.31.2"  # [MISSING] align với K8s version

    ```

### 4.2. `tasks/preflight.yml` (mới — đầy đủ)

```
---
- name: Ensure required Kubernetes inventory groups exist
  ansible.builtin.assert:
    that:
      - "'k8s_masters' in groups"
      - groups['k8s_masters'] | length > 0
    fail_msg: >-
      Inventory phải định nghĩa group 'k8s_masters' với tối thiểu 1 host.
    quiet: true
  tags: [preflight, always]

- name: Validate Kubernetes core configuration
  ansible.builtin.assert:
    that:
      - k8s_cni_plugin in ['cilium', 'calico', 'flannel']
      - k8s_pod_subnet != k8s_service_subnet
      - (k8s_control_plane_endpoint_port | int) > 0
      - (k8s_control_plane_endpoint_port | int) < 65536
    fail_msg: >-
      Cấu hình lõi không hợp lệ: kiểm tra k8s_cni_plugin,
      k8s_pod_subnet/k8s_service_subnet và k8s_control_plane_endpoint_port.
    quiet: true
  tags: [preflight, always]

- name: Validate HA control plane requires an API endpoint
  ansible.builtin.assert:
    that:
      - k8s_control_plane_endpoint | length > 0
    fail_msg: >-
      Cụm có {{ groups['k8s_masters'] | length }} control plane nodes nhưng
      k8s_control_plane_endpoint đang rỗng. Khai báo VIP/DNS của API
      Load Balancer (ví dụ k8s_control_plane_endpoint: "10.0.1.20").
    quiet: true
  when: groups['k8s_masters'] | length > 1
  tags: [preflight, always]

- name: Validate control plane endpoint format
  ansible.builtin.assert:
    that:
      - "':' not in k8s_control_plane_endpoint"
    fail_msg: >-
      k8s_control_plane_endpoint chỉ chứa hostname hoặc IPv4, không kèm port.
      Dùng k8s_control_plane_endpoint_port cho port.
    quiet: true
  when: k8s_control_plane_endpoint | length > 0
  tags: [preflight, always]

- name: Validate API load balancer mode and endpoint
  ansible.builtin.assert:
    that:
      - k8s_api_lb_mode in ['haproxy_keepalived', 'external']
      - (not (k8s_api_lb_enabled | bool)) or
        (k8s_control_plane_endpoint | length > 0)
    fail_msg: >-
      k8s_api_lb_mode phải là 'haproxy_keepalived' hoặc 'external'; khi bật
      k8s_api_lb_enabled phải khai báo k8s_control_plane_endpoint.
    quiet: true
  tags: [preflight, always]

- name: Validate HAProxy + Keepalived API load balancer settings
  when:
    - k8s_api_lb_enabled | bool
    - k8s_api_lb_mode == 'haproxy_keepalived'
  block:
    - name: Validate API load balancer variables
      ansible.builtin.assert:
        that:
          - k8s_api_lb_vip is match('^(\d{1,3}\.){3}\d{1,3}$')
          - k8s_api_lb_vrrp_auth_pass | length > 0
          - k8s_api_lb_vrrp_auth_pass | length <= 8
          - k8s_api_lb_group in groups
          - groups[k8s_api_lb_group] | length >= 2
          - (groups[k8s_api_lb_group] | intersect(_k8s_cluster_nodes)) == []
        fail_msg: >-
          Cấu hình API LB nội bộ không hợp lệ. Yêu cầu: k8s_api_lb_vip là IPv4;
          vault_k8s_api_lb_vrrp_auth_pass đã khai báo (tối đa 8 ký tự);
          group k8s_api_lb_group tồn tại, tối thiểu 2 node và KHÔNG trùng
          k8s_cluster (HAProxy bind 6443 sẽ xung đột kube-apiserver).
        quiet: true
      tags: [preflight, always]

    - name: Validate control plane endpoint matches API LB VIP
      ansible.builtin.assert:
        that:
          - k8s_control_plane_endpoint == k8s_api_lb_vip
        fail_msg: >-
          k8s_control_plane_endpoint đang là IP nhưng khác k8s_api_lb_vip.
          Với LB nội bộ, endpoint phải là VIP hoặc hostname (DNS) trỏ về VIP.
        quiet: true
      when: k8s_control_plane_endpoint is match('^(\d{1,3}\.){3}\d{1,3}$')
      tags: [preflight, always]

- name: Fail fast on addons without implementation
  ansible.builtin.assert:
    that:
      - not (k8s_addons.metrics_server | default(false) | bool)
      - not (k8s_addons.ingress_nginx | default(false) | bool)
      - not (k8s_addons.cert_manager | default(false) | bool)
      - not (k8s_addons.metallb | default(false) | bool)
      - not (k8s_addons.longhorn | default(false) | bool)
    fail_msg: >-
      Các addon metrics_server/ingress_nginx/cert_manager/metallb/longhorn
      chưa được implement (file task rỗng). Tắt flag hoặc bổ sung task tương
      ứng trước khi bật.
    quiet: true
  tags: [preflight, always]

- name: Validate etcd S3 backup credentials
  ansible.builtin.assert:
    that:
      - k8s_etcd_s3_access_key | length > 0
      - k8s_etcd_s3_secret_key | length > 0
    fail_msg: >-
      Khi bật etcd_backup phải khai báo vault_k8s_etcd_s3_access_key và
      vault_k8s_etcd_s3_secret_key trong Ansible Vault.
    quiet: true
  when: k8s_addons.etcd_backup | default(false) | bool
  tags: [preflight, always]

```

### 4.3. `tasks/loadbalancer/*` (mới)

```
# tasks/loadbalancer/main.yml
---
- name: Install API load balancer packages
  ansible.builtin.import_tasks: install.yml
  tags: [loadbalancer, k8s_api_lb, k8s_api_lb_install]

- name: Configure API load balancer (HAProxy + Keepalived)
  ansible.builtin.import_tasks: configure.yml
  tags: [loadbalancer, k8s_api_lb, k8s_api_lb_config]

- name: Manage API load balancer services
  ansible.builtin.import_tasks: service.yml
  tags: [loadbalancer, k8s_api_lb, k8s_api_lb_service]

```

```
# tasks/loadbalancer/install.yml
---
- name: "Kubernetes | API LB | Install HAProxy, Keepalived and curl"
  ansible.builtin.package:
    name:
      - haproxy
      - keepalived
      - curl
    state: present
  tags: [loadbalancer, k8s_api_lb, k8s_api_lb_install]

- name: "Kubernetes | API LB | Install SELinux policy tools (RedHat)"
  ansible.builtin.dnf:
    name:
      - policycoreutils-python-utils
      - python3-libselinux
    state: present
  when: ansible_facts['os_family'] == 'RedHat'
  tags: [loadbalancer, k8s_api_lb, k8s_api_lb_install]

- name: "Kubernetes | API LB | Label HAProxy API port for SELinux"
  community.general.seport:
    ports: "{{ k8s_control_plane_endpoint_port }}"
    proto: tcp
    setype: http_port_t
    state: present
  when:
    - ansible_facts['os_family'] == 'RedHat'
    - ansible_facts.get('selinux', {}).get('status', 'disabled') == 'enabled'
  tags: [loadbalancer, k8s_api_lb, k8s_api_lb_install]

```

```
# tasks/loadbalancer/configure.yml
---
- name: "Kubernetes | API LB | Allow non-local bind for VIP"
  ansible.posix.sysctl:
    name: net.ipv4.ip_nonlocal_bind
    value: "1"
    sysctl_set: true
    state: present
    reload: true
  tags: [loadbalancer, k8s_api_lb, k8s_api_lb_config]

- name: "Kubernetes | API LB | Ensure HAProxy directories exist"
  ansible.builtin.file:
    path: "{{ item.path }}"
    state: directory
    owner: root
    group: "{{ item.group }}"
    mode: "0755"
  loop:
    - path: /etc/haproxy
      group: root
    - path: /var/lib/haproxy
      group: haproxy
  tags: [loadbalancer, k8s_api_lb, k8s_api_lb_config]

- name: "Kubernetes | API LB | Deploy HAProxy configuration"
  ansible.builtin.template:
    src: k8s-api-haproxy.cfg.j2
    dest: /etc/haproxy/haproxy.cfg
    owner: root
    group: root
    mode: "0640"
    validate: "haproxy -c -f %s"
  notify: Reload haproxy
  tags: [loadbalancer, k8s_api_lb, k8s_api_lb_config]

- name: "Kubernetes | API LB | Ensure Keepalived config directory exists"
  ansible.builtin.file:
    path: /etc/keepalived
    state: directory
    owner: root
    group: root
    mode: "0755"
  tags: [loadbalancer, k8s_api_lb, k8s_api_lb_config]

- name: "Kubernetes | API LB | Deploy Keepalived health check script"
  ansible.builtin.template:
    src: k8s-api-lb-healthcheck.sh.j2
    dest: "{{ k8s_api_lb_healthcheck_script_path }}"
    owner: root
    group: root
    mode: "0755"
  notify: Reload keepalived
  tags: [loadbalancer, k8s_api_lb, k8s_api_lb_config]

- name: "Kubernetes | API LB | Deploy Keepalived configuration"
  ansible.builtin.template:
    src: k8s-api-keepalived.conf.j2
    dest: /etc/keepalived/keepalived.conf
    owner: root
    group: root
    mode: "0640"
    validate: "keepalived -t -f %s"
  no_log: true
  notify: Reload keepalived
  tags: [loadbalancer, k8s_api_lb, k8s_api_lb_config]

```

```
# tasks/loadbalancer/service.yml
---
- name: "Kubernetes | API LB | Ensure HAProxy service is enabled and started"
  ansible.builtin.systemd_service:
    name: haproxy
    state: started
    enabled: true
  tags: [loadbalancer, k8s_api_lb, k8s_api_lb_service]

- name: "Kubernetes | API LB | Ensure Keepalived service is enabled and started"
  ansible.builtin.systemd_service:
    name: keepalived
    state: started
    enabled: true
  tags: [loadbalancer, k8s_api_lb, k8s_api_lb_service]

```

### 4.4. Templates mới

```
# templates/k8s-api-haproxy.cfg.j2
# ============================================================
# {{ ansible_managed }}
# HAProxy TCP passthrough cho Kubernetes API server (port {{ k8s_control_plane_endpoint_port }})
# ============================================================

global
    log /dev/log local0
    log /dev/log local1 notice
    chroot /var/lib/haproxy
    stats socket /run/haproxy/admin.sock mode 660 level admin expose-fd listeners
    stats timeout 30s
    user haproxy
    group haproxy
    daemon
    maxconn {{ k8s_api_lb_maxconn | default(20000) }}

defaults
    log global
    mode tcp
    option tcplog
    option dontlognull
    option redispatch
    retries 3
    timeout connect {{ k8s_api_lb_timeout_connect | default('5s') }}
    timeout client {{ k8s_api_lb_timeout_client | default('50s') }}
    timeout server {{ k8s_api_lb_timeout_server | default('50s') }}
    timeout check {{ k8s_api_lb_timeout_check | default('5s') }}

frontend k8s_api_frontend
    bind *:{{ k8s_control_plane_endpoint_port | default(6443) }}
    mode tcp
    option tcplog
    default_backend k8s_api_backend

backend k8s_api_backend
    mode tcp
    balance {{ k8s_api_lb_balance_algorithm | default('roundrobin') }}
    option tcp-check
    tcp-check connect port {{ k8s_control_plane_endpoint_port | default(6443) }} ssl verify none
    default-server inter {{ k8s_api_lb_backend_check_interval | default(3) }}s rise {{ k8s_api_lb_backend_check_rise | default(2) }} fall {{ k8s_api_lb_backend_check_fall | default(3) }}
{% for host in groups['k8s_masters'] %}
    server {{ host | replace('.', '-') }} {{ hostvars[host]['ansible_host'] | default(host) }}:{{ k8s_control_plane_endpoint_port | default(6443) }} check
{% endfor %}

```

```
# templates/k8s-api-keepalived.conf.j2
# ============================================================
# {{ ansible_managed }}
# Keepalived VRRP cho Kubernetes API VIP
# ============================================================
global_defs {
    router_id {{ k8s_api_lb_router_id | default(inventory_hostname) }}
    script_user root
    enable_script_security
}

{% if k8s_api_lb_healthcheck_enabled | default(true) | bool %}
vrrp_script chk_k8s_api {
    script "{{ k8s_api_lb_healthcheck_script_path | default('/usr/local/bin/k8s-api-lb-healthcheck.sh') }}"
    interval {{ k8s_api_lb_healthcheck_interval | default(2) }}
    timeout {{ k8s_api_lb_healthcheck_timeout | default(2) }}
    weight {{ k8s_api_lb_healthcheck_weight | default(-40) }}
    fall {{ k8s_api_lb_healthcheck_fall | default(3) }}
    rise {{ k8s_api_lb_healthcheck_rise | default(2) }}
}
{% endif %}

vrrp_instance {{ k8s_api_lb_vrrp_instance_name | default('VI_K8S_API') }} {
    state {{ k8s_api_lb_state }}
    interface {{ k8s_api_lb_interface }}
    virtual_router_id {{ k8s_api_lb_vrrp_virtual_router_id | default(61) }}
    priority {{ k8s_api_lb_priority }}
    advert_int {{ k8s_api_lb_advert_int | default(1) }}
{% if k8s_api_lb_nopreempt | default(false) | bool %}
    nopreempt
{% endif %}
{% if k8s_api_lb_unicast_peers | default([]) | length > 0 %}
    unicast_src_ip {{ k8s_api_lb_unicast_src_ip }}
    unicast_peer {
{% for peer in k8s_api_lb_unicast_peers %}
        {{ peer }}
{% endfor %}
    }
{% endif %}
    authentication {
        auth_type PASS
        auth_pass {{ k8s_api_lb_vrrp_auth_pass[:8] }}
    }
    virtual_ipaddress {
        {{ k8s_api_lb_vip }}/{{ k8s_api_lb_vip_prefixlen | default(24) }} dev {{ k8s_api_lb_interface }}
    }
{% if k8s_api_lb_healthcheck_enabled | default(true) | bool %}
    track_script {
        chk_k8s_api
    }
{% endif %}
}

```

```
# templates/k8s-api-lb-healthcheck.sh.j2
#!/bin/sh
# {{ ansible_managed }}
# Kiểm tra end-to-end: Keepalived -> HAProxy local -> kube-apiserver /healthz
set -eu
exec /usr/bin/curl -skf --max-time {{ k8s_api_lb_healthcheck_timeout | default(2) }}\
  "https://127.0.0.1:{{ k8s_control_plane_endpoint_port | default(6443) }}{{ k8s_api_lb_healthcheck_path | default('/healthz') }}"\
  >/dev/null 2>&1

```

### 4.5. Các thay đổi chính ở file đã sửa

**`tasks/main.yml`**

```
---
- name: 0\. Validate cluster and API load balancer configuration
  ansible.builtin.import_tasks: preflight.yml
  tags: [preflight, always]

- name: 1\. Prepare all Kubernetes nodes (OS, Containerd, Kubeadm/Kubelet)
  ansible.builtin.include_tasks: common/main.yml
  when:
    - "'k8s_masters' in group_names or 'k8s_workers' in group_names"
  tags: [common]

- name: 2\. Configure Kubernetes API load balancer (HAProxy + Keepalived)
  ansible.builtin.include_tasks: loadbalancer/main.yml
  when:
    - k8s_api_lb_enabled | bool
    - k8s_api_lb_mode == 'haproxy_keepalived'
    - inventory_hostname in groups.get(k8s_api_lb_group, [])
  tags: [loadbalancer, k8s_api_lb]

- name: 3\. Setup Control Plane
  ansible.builtin.include_tasks: control_plane/main.yml
  when: "'k8s_masters' in group_names"
  tags: [control_plane]

- name: 4\. Join Worker Nodes
  ansible.builtin.include_tasks: worker/main.yml
  when: "'k8s_workers' in group_names"
  tags: [worker]

- name: 5\. Deploy cluster addons
  ansible.builtin.include_tasks: addons/main.yml
  when: inventory_hostname == groups['k8s_masters'][0]
  tags: [addons]

- name: 6\. Verify cluster
  ansible.builtin.include_tasks: verify.yml
  when: inventory_hostname == groups['k8s_masters'][0]
  tags: [verify]

```

**`tasks/control_plane/init.yml`**

```
---
- name: Check if Kubernetes control plane is already initialized
  ansible.builtin.stat:
    path: /etc/kubernetes/admin.conf
  register: k8s_admin_conf
  tags: [control_plane, init]

- name: Initialize Kubernetes cluster with kubeadm
  ansible.builtin.command:
    cmd: >-
      kubeadm init
      --kubernetes-version=v{{ k8s_patch_version.split('-')[0] }}
      --pod-network-cidr={{ k8s_pod_subnet }}
      --service-cidr={{ k8s_service_subnet }}
      {% if k8s_control_plane_endpoint | length > 0 %}
      --control-plane-endpoint={{ _k8s_control_plane_endpoint_address }}
      --upload-certs
      {% else %}
      --apiserver-advertise-address={{ ansible_facts['default_ipv4']['address'] }}
      {% endif %}
      {% if _k8s_apiserver_extra_sans | length > 0 %}
      --apiserver-cert-extra-sans={{ _k8s_apiserver_extra_sans | join(',') }}
      {% endif %}
  when: not k8s_admin_conf.stat.exists
  register: k8s_kubeadm_init_result
  changed_when: k8s_kubeadm_init_result.rc == 0
  tags: [control_plane, init]

```

**`tasks/control_plane/join.yml`**

```
---
- name: Check if secondary control plane node has already joined
  ansible.builtin.stat:
    path: /etc/kubernetes/kubelet.conf
  register: k8s_cp_kubelet_conf
  tags: [control_plane, join]

- name: Validate control plane endpoint before joining
  ansible.builtin.assert:
    that:
      - k8s_control_plane_endpoint | length > 0
    fail_msg: >-
      Thiếu k8s_control_plane_endpoint cho cụm HA. Khai báo VIP/DNS của API
      Load Balancer trước khi join control plane node.
    quiet: true
  when: not k8s_cp_kubelet_conf.stat.exists
  tags: [control_plane, join, always]

- name: Generate join token on primary control plane
  ansible.builtin.command:
    cmd: >-
      kubeadm token create --print-join-command --ttl 15m
      --kubeconfig=/etc/kubernetes/admin.conf
  delegate_to: "{{ groups['k8s_masters'][0] }}"
  register: k8s_cp_join_cmd_raw
  changed_when: false
  no_log: true
  when: not k8s_cp_kubelet_conf.stat.exists
  tags: [control_plane, join]

- name: Upload control plane certificates and get certificate key
  ansible.builtin.command:
    cmd: >-
      kubeadm init phase upload-certs --upload-certs
      --kubeconfig=/etc/kubernetes/admin.conf
  delegate_to: "{{ groups['k8s_masters'][0] }}"
  register: k8s_cp_cert_key_raw
  changed_when: false
  no_log: true
  when: not k8s_cp_kubelet_conf.stat.exists
  tags: [control_plane, join]

- name: Join secondary control plane node to cluster
  ansible.builtin.command:
    cmd: >-
      {{ k8s_cp_join_cmd_raw.stdout }}
      --control-plane
      --certificate-key {{ k8s_cp_cert_key_raw.stdout_lines[-1] | trim }}
      --apiserver-advertise-address {{ ansible_facts['default_ipv4']['address'] }}
  when: not k8s_cp_kubelet_conf.stat.exists
  register: k8s_cp_join_result
  changed_when: k8s_cp_join_result.rc == 0
  no_log: true
  tags: [control_plane, join]

```

**`tasks/worker/join.yml`** — điểm chính:

-   Chỉ tạo token qua delegate khi `/etc/kubernetes/kubelet.conf` chưa tồn tại, `--ttl 15m`, `--kubeconfig=/etc/kubernetes/admin.conf`, `no_log: true`.
-   `kubectl wait/ready`, `kubectl get --show-labels` và `kubectl label` đều dùng `--kubeconfig=/etc/kubernetes/admin.conf`.
-   Check `"'node-role.kubernetes.io/worker=' not in k8s_worker_labels.stdout"` trước khi label để đảm bảo lần 2 `changed=0`.

**`tasks/control_plane/cni.yml`** — điểm chính:

-   Đầu file thêm wait API qua endpoint/LB:

```
- name: Wait for Kubernetes API endpoint (through LB) to be healthy
  ansible.builtin.command:
    argv:
      - curl
      - --silent
      - --show-error
      - --fail
      - --max-time
      - "5"
      - --cacert
      - /etc/kubernetes/pki/ca.crt
      - "https://{{ _k8s_verify_api_endpoint }}/healthz"
  register: k8s_api_endpoint_health
  until: k8s_api_endpoint_health.rc == 0
  retries: 30
  delay: 2
  changed_when: false

```

-   Apply Calico/Flannel bằng `kubernetes.core.k8s` thay vì `kubectl apply` command.
-   Calico `IP_AUTODETECTION_METHOD`: đọc giá trị hiện tại bằng `kubectl get ... jsonpath`, chỉ `set env` khi khác biến cấu hình (hết `changed_when: true` mỗi lần chạy).

**`tasks/verify.yml`** — thêm kiểm tra TLS/SAN/health qua endpoint:

```
- name: Verify Kubernetes API health through control plane endpoint
  ansible.builtin.command:
    argv:
      - curl
      - --silent
      - --show-error
      - --fail
      - --max-time
      - "10"
      - --cacert
      - /etc/kubernetes/pki/ca.crt
      - "https://{{ _k8s_verify_api_endpoint }}/healthz"
  register: k8s_api_healthz
  changed_when: false
  retries: 12
  delay: 5
  until: k8s_api_healthz.rc == 0
  tags: [verify]

```

**`tasks/addons/etcd_backup.yml`**

```
---
- name: Deploy etcd S3 backup Secret and CronJob
  kubernetes.core.k8s:
    state: present
    apply: true
    kubeconfig: /etc/kubernetes/admin.conf
    definition: >-
      {{
        lookup(
          'ansible.builtin.template',
          role_path ~ '/templates/etcd-backup-cronjob.yaml.j2'
        ) | from_yaml_all | list
      }}
  no_log: true
  tags: [addons, etcd_backup]

```

Template `templates/etcd-backup-cronjob.yaml.j2` giữ Secret tạo từ biến vault, thêm `concurrencyPolicy: Forbid`, image/biến cấu hình hóa.

**`handlers/main.yml`**: giữ `Restart containerd`, `Restart kubelet`; thêm `Reload haproxy`, `Reload keepalived`; bỏ handler `Apply sysctl settings` không còn dùng.

**`tasks/common/containerd.yml`**: dùng `notify: Restart containerd` khi config đổi; vẫn restart containerd khi CRI plugin thiếu; đảm bảo lần 2 không changed.

**`tasks/common/os_redhat.yml`**: sửa repo Docker CE (`download.docker.com/linux/centos`), repo Kubernetes (`pkgs.k8s.io/core:/stable:/v{{ k8s_version }}/rpm/`), bỏ `exclude`, thêm `container-selinux`, `python3-libselinux`, SELinux state theo biến `k8s_selinux_state`.

**`tasks/control_plane/kubeconfig.yml`**: copy `admin.conf` cho user non-root chỉ khi `k8s_kubeconfig_distribute_user: true` (mặc định `false`).

### Ngoài `roles/kubernetes/` — chưa sửa theo ràng buộc, cần bổ sung khi triển khai production

-   `playbooks/kubernetes_setup.yml`:
    -   `hosts: k8s_cluster:k8s_loadbalancers`
    -   bỏ `k8s_control_plane_endpoint: ""`, đặt VIP/DNS thực tế + `k8s_control_plane_endpoint_port: 6443`
    -   khai báo `k8s_api_lb_enabled: true`, `k8s_api_lb_mode: haproxy_keepalived`, `k8s_api_lb_group: k8s_loadbalancers`, `k8s_api_lb_vip: "<VIP>"`
-   Inventory production/staging:
    -   thêm group `k8s_loadbalancers` gồm ≥ 2 host chuyên dụng (không trùng IP control plane/worker)
    -   migrate biến cũ trong `group_vars/k8s_cluster.yml` (`control_plane_endpoint`, `cni`, `kubernetes_version`, ...) sang `k8s_*`
    -   thêm `vault_k8s_api_lb_vrrp_auth_pass` (≤ 8 ký tự), và `vault_k8s_etcd_s3_access_key` / `vault_k8s_etcd_s3_secret_key` nếu bật `etcd_backup`
-   Câu hỏi cần xác nhận (**[MISSING]**):
    -   VIP/prefixlen/interface VRRP thực tế; endpoint là IP VIP hay DNS domain?
    -   Inventory LB production gồm những host nào? LB có cùng L2 với control plane không (multicast VRRP) hay cần unicast peers?
    -   Phiên bản Kubernetes/containerd/Flannel/etcd-backup image khả dụng trên mirror nội bộ.
    -   Có bật firewall/SELinux enforcing không và danh sách port được phép?
    -   Endpoint S3/MinIO, bucket và credentials cho etcd backup.

5\. Checklist kiểm thử
----------------------

Các kiểm tra đã chạy trong phiên này:

-   [x]  Parse YAML toàn bộ `roles/kubernetes/`: 0 lỗi.
-   [x]  Parse Jinja toàn bộ `templates/*.j2`: 0 lỗi.
-   [x]  Render thử `k8s-api-haproxy.cfg.j2`, `k8s-api-keepalived.conf.j2`, `k8s-api-lb-healthcheck.sh.j2`, `etcd-backup-cronjob.yaml.j2` với inventory giả (3 master, 2 LB): render đúng, etcd manifest parse ra 2 document `Secret`/`CronJob`.
-   [x]  Chạy thử `preflight.yml` với inventory giả: pass các assert (gồm VIP/endpoint/group/vault).
-   [x]  `ansible-playbook --syntax-check playbooks/kubernetes_setup.yml`: pass (lưu ý alias shell `ansible-playbook` đang trỏ vào docker; dùng `/home/supercoach/.local/bin/ansible-playbook` hoặc `command ansible-playbook`).
-   [x]  `ansible-lint --offline roles/kubernetes/`: không còn lỗi `yaml/*`; còn lại **chỉ** rule `var-naming[no-role-prefix]` do prefix `k8s_` có sẵn trong role (cần `.ansible-lint` skip rule hoặc rename toàn repo nếu CI bắt buộc zero).
-   [ ]  Chưa chạy thật trên staging/production và chưa xác nhận `changed=0` lần 2 (cần môi trường host thật).

Checklist chạy trên môi trường thật:

```
# 1. Kiểm tra cú pháp & lint
command ansible-playbook --syntax-check playbooks/kubernetes_setup.yml
ansible-lint roles/kubernetes/
yamllint roles/kubernetes/

# 2. Dry-run
command ansible-playbook -i inventories/production/hosts playbooks/kubernetes_setup.yml\
  --check --diff\
  -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy"\
  --vault-password-file .vault_pass

# 3. Chạy thật lần 1
command ansible-playbook -i inventories/production/hosts playbooks/kubernetes_setup.yml\
  -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy"\
  --vault-password-file .vault_pass

# 4. Chạy lần 2 — bắt buộc changed=0 trên tất cả host (cfg/task idempotent)
command ansible-playbook -i inventories/production/hosts playbooks/kubernetes_setup.yml\
  -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy"\
  --vault-password-file .vault_pass
# Xác nhận: PLAY RECAP ... changed=0 trên k8s_masters, k8s_workers, k8s_loadbalancers

# 5. Kiểm tra endpoint API qua LB + TLS/SAN
curl --silent --show-error --fail\
  --cacert /etc/kubernetes/pki/ca.crt\
  https://<VIP_HOẶC_DNS>:6443/healthz
# Kỳ vọng: ok

echo | openssl s_client -connect <VIP>:6443 -servername <endpoint-host> 2>/dev/null\
  | openssl x509 -noout -text | grep -A2 "Subject Alternative Name"
# Kỳ vọng: SAN chứa endpoint hostname/IP, VIP (nếu bật LB nội bộ) và các extra SANs

# 6. Kiểm tra trạng thái cluster & LB
kubectl --kubeconfig /etc/kubernetes/admin.conf get nodes -o wide
kubectl --kubeconfig /etc/kubernetes/admin.conf get pods -n kube-system -o wide

# Trên node LB:
systemctl status haproxy keepalived --no-pager
ip addr show | grep <VIP>
echo 'show stat' | socat stdio /run/haproxy/admin.sock | grep k8s_api_backend

# 7. Kiểm tra failover LB (test window):
# - Dừng haproxy/keepalived trên node đang giữ VIP -> VIP chuyển sang node còn lại,
#   curl /healthz vẫn trả "ok".
# - Dừng kube-apiserver trên 1 control plane -> HAProxy backend chuyển DOWN,
#   traffic đi qua các control plane còn lại.

```

Lưu ý vận hành: khi upgrade role này lên môi trường đã có cluster, các node đã join sẽ skip token/join nhờ kiểm tra `/etc/kubernetes/kubelet.conf`, nên chạy lại role không xoay token/cert-key và không mutate cluster.