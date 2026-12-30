Dùng skill ansible-role-helm-builder tạo role triển khai cert-manager phiên bản v1.22.0"


Thứ tự chạy theo playbooks/observability.yml (Ansible luôn chạy theo thứ tự khai báo trong roles:, chứ không theo thứ tự --tags truyền vào):

k8s/observability_common — tạo namespace monitoring, Secret observability-minio-secret (và CA ConfigMap nếu có). Phải chạy đầu tiên vì Loki/Tempo cần Secret này.
k8s/loki — SimpleScalable, đẩy dữ liệu vào MinIO; tạo service loki-gateway.
k8s/tempo — distributed tracing, dùng MinIO; tạo tempo-distributed-gateway và tempo-distributed-distributor:4317.
k8s/kube_prometheus_stack — Prometheus + Grafana; datasource Loki/Tempo trỏ tới gateway của bước 2, 3; Prometheus bật enableRemoteWriteReceiver cho Tempo metrics-generator.
k8s/grafana_alloy — DaemonSet thu log gửi lên loki-gateway và OTLP traces gửi lên tempo-distributed-distributor:4317. Nên chạy sau cùng để đích đến đã sẵn sàng.
Ví dụ:


# Chạy toàn bộ theo đúng thứ tự trên
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml \
  --vault-password-file .vault_pass

# Chạy từng nhóm (tag) — vẫn theo thứ tự play
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags common ...
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags loki ...
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags tempo ...
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags prometheus ...  # hoặc grafana
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags alloy ...

# Chạy nhiều tag cùng lúc (vẫn theo thứ tự role: common → loki → tempo → prometheus/grafana → alloy)
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags common,loki,tempo,prometheus,alloy ...
Lưu ý:

prometheus và grafana cùng trỏ tới role kube_prometheus_stack (một Helm release duy nhất), nên chạy tag nào cũng deploy cả Prometheus + Grafana.
Task preflight có tag always nên sẽ luôn chạy để assert biến trước khi deploy.
Nếu chạy tách lẻ thủ công, bắt buộc common phải chạy trước loki/tempo (cần Secret MinIO).
===============================

# 1. Trên host: lấy admin.conf từ master về ~/.kube/config
mkdir -p ~/.kube
scp root@192.168.56.11:/etc/kubernetes/admin.conf ~/.kube/config
chmod 600 ~/.kube/config

# 2. Dựng lại container để áp dụng mount + ENV mới
./ansible-docker.sh up

# 3. Kiểm tra bên trong container
./ansible-docker.sh shell
cd /workspace
echo $KUBECONFIG          # -> /root/.kube/config
helm list -A              # phải thấy các release trong cluster

# 4. Chạy playbook
ansible-playbook -i inventories/staging/hosts playbooks/k8s/metallb.yml -Dv


cat /etc/haproxy/conf.d/20_minio.cfg 
# Ansible managed
frontend minio_api_front
    bind *:9000
    mode tcp
    option tcplog
    default_backend minio_api_back

backend minio_api_back
    mode tcp
    balance roundrobin
    option tcp-check
    server minio-01 192.168.56.21:9000 check inter 5s fall 3 rise 2
    server minio-02 192.168.56.22:9000 check inter 5s fall 3 rise 2

frontend minio_console_front
    bind *:9001
    mode tcp
    option tcplog
    default_backend minio_console_back

backend minio_console_back
    mode tcp
    balance source
    option tcp-check
    server minio-01 192.168.56.21:9001 check inter 5s fall 3 rise 2
    server minio-02 192.168.56.22:9001 check inter 5s fall 3 rise 2

sudo cat /etc/keepalived/keepalived.conf
# ============================================================
# Ansible managed
# Keepalived VRRP Configuration
# ============================================================

global_defs {
    router_id stg-lb-01
    script_user root
    enable_script_security
}

vrrp_script chk_service {
    script "/usr/bin/killall -0 haproxy"
    interval 2
    timeout 2
    weight 20
    fall 2
    rise 2
}

vrrp_instance VI_1 {
    state BACKUP
    interface eth1
    virtual_router_id 51
    priority 100
    advert_int 1


    authentication {
        auth_type PASS
        auth_pass MySecret
    }

    virtual_ipaddress {
        192.168.56.30/24
    }

    track_script {
        chk_service
    }
}



hay chay cau lenh "ansible-playbook -i inventories/staging/hosts playbooks/rabbitmq.yml -Dv -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy" --vault-password-file .vault_pass 2>&1"  fix code neu gap loi den khi moi thu ok

- **Nhiệm vụ:** Thiết kế và viết bộ mã Ansible (roles, playbook, templates, defaults/vars) để triển khai **Kube-Prometheus-Stack** cho môi trường production, hỗ trợ custom values Helm chart, bật/tắt linh hoạt các phần mở rộng (**HolmesGPT**, **Grafana Loki + Fluent Bit**) và tích hợp lưu trữ **MinIO** (object storage cho metrics/logs/backup nếu cấu hình).
- **Bối cảnh:** Dành cho team Platform/DevOps vận hành cụm Kubernetes production, cần chuẩn hóa automation, dễ bảo trì theo môi trường, tái sử dụng hạ tầng sẵn có và tuân thủ Ansible best practices.
- **Dữ liệu:**
  - Roles có sẵn cần tái sử dụng: `pkg_install` (cài packages), `helm_base` (quản lý repo/deploy Helm chart), `firewall_base` (mở/quản lý firewall port).
  - Các thành phần tích hợp tùy chọn: Helm values tùy biến cho `kube-prometheus-stack`, hook/module cho `HolmesGPT`, pipeline log `Grafana Loki` + `Fluent Bit`, và endpoint/bucket/credentials của `MinIO`.
  - [Dán thêm tại đây nếu có: cây thư mục repo hiện tại, biến/interface thật của `pkg_install` / `helm_base` / `firewall_base`, phiên bản Kubernetes/Helm, danh sách port cần mở.]
- **Ràng buộc:**
  - Tuân thủ Ansible best practices: FQCN (`ansible.builtin.*`, `kubernetes.core.*`), idempotent, tách biệt `defaults`/`vars`/`tasks`/`handlers`/`templates`, hạn chế lạm dụng `shell`/`command`, đặt tên task rõ ràng, dùng `no_log` cho secret.
  - Tuyệt đối không lặp code (DRY): gom logic chung vào `helm_base` hoặc task/template dùng chung; cấu hình mở rộng qua biến/feature flags và `include_role`/`import_role` có điều kiện.
  - Không tự bịa interface của `pkg_install`, `helm_base`, `firewall_base` nếu chưa có dữ liệu — nếu thiếu, đánh dấu `[CẦN XÁC NHẬN]` và đưa adapter/wrapper rõ ràng.
  - Không hardcode credential, endpoint production hay secret trong file Git.
- **Định dạng:**
  - Cây thư mục hoàn chỉnh (inventory/group_vars, playbooks, roles).
  - Mã nguồn đầy đủ cho từng file trọng yếu (playbook chính, role `k8s_prometheus` hoặc các role tách biệt, file `defaults/main.yml`, templates values Helm dạng Jinja2, ví dụ bật HolmesGPT / Loki+Fluent Bit / MinIO).
  - Hướng dẫn ngắn gọn cách chạy (`ansible-playbook --check`, deploy, verify) và danh sách `[CẦN XÁC NHẬN]` / rủi ro production.



  ===================
  Đây là cấu trúc của 1 prompt tiêu biểu
- Nhiệm vụ: AI cần làm gì? Ví dụ “Tóm tắt tài liệu”.
- Bối cảnh: cho ai, để làm gì? Ví dụ “Cho người mới, để chuẩn bị họp”.
- Dữ liệu: dựa trên thông tin nào? Ví dụ tệp hay đoạn văn bạn đưa vào.
- Ràng buộc: điều gì được làm, điều gì không? Ví dụ “Chỉ dùng nội dung cung cấp, đánh dấu chỗ thiếu”.
- Định dạng: kết quả trông thế nào? Ví dụ “Năm gạch đầu dòng và ba câu hỏi”.
=> Dựa vào cấu trúc trên hãy doc lai ansible role "roles/kubernetes" tạo ra 1 prompt tốt nhất cho việc triển khai kubernetes triển khai cho production với tiêu chí them setup loadbalancer cho kubernetes api 

