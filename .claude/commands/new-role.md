Tạo Ansible role mới theo yêu cầu: $ARGUMENTS
Quy trình thực hiện tiết kiệm token:
1. Chỉ đọc `roles/pkg_install/defaults/main.yml` và `roles/firewall_base/defaults/main.yml` để biết interface đầu vào (không đọc toàn bộ repo).
2. Tạo khung role mới trong `roles/` tách nhỏ tasks (`preflight.yml`, `install.yml`, `configure.yml`, `service.yml`, `verify.yml`).
3. Tạo playbook gọi role tương ứng trong `playbooks/`.
4. Chạy `ansible-lint` và gọi subagent `ansible-reviewer` để nghiệm thu.
