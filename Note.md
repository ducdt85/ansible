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

