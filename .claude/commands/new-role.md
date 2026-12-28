Tạo Ansible role mới: $ARGUMENTS

Thực hiện đúng các bước sau để tiết kiệm token:
1. Chỉ đọc `roles/pkg_install/defaults/main.yml`, `roles/firewall_base/defaults/main.yml` và `roles/helm_base/defaults/main.yml` (nếu liên quan K8s). Không đọc các roles khác.
2. Tạo khung role trong `roles/` tách nhỏ tasks (`preflight.yml`, `install.yml`, `configure.yml`, `service.yml`, `verify.yml`).
3. Tạo playbook gọi role trong `playbooks/`.
4. Chạy `ansible-lint` và `ansible-playbook --syntax-check` để kiểm tra.
