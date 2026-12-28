# Ansible Repository Rules

## 1. Core Principles (DRY & Best Practices)
- **Tái sử dụng Base Roles (Bắt buộc)**: Không viết lại logic cài gói, mở port hay deploy Helm nếu đã có role nền:
  - Cài đặt packages: Dùng `include_role: name=pkg_install` (truyền biến danh sách gói).
  - Cấu hình Firewall: Dùng `include_role: name=firewall_base`.
  - Deploy Helm Chart: Dùng `include_role: name=helm_base`.
  - Base OS/Sysctl/SSH/NTP: Đã có trong role `common`.
- **FQCN**: Bắt buộc dùng Fully Qualified Collection Names (ví dụ: `ansible.builtin.copy`, `community.general.ufw`).
- **Idempotency**: Mọi task dùng `command`/`shell` bắt buộc có `creates`, `removes` hoặc `changed_when`.

## 2. Role Structure Standard
Mỗi role mới chỉ tạo đúng các thư mục cần thiết: `defaults/main.yml`, `tasks/main.yml`, `handlers/main.yml`, `templates/`, `meta/main.yml`.
- Tách OS-specific vars/tasks theo `{{ ansible_os_family }}.yml` (Debian, RedHat) thay vì viết `when` lặp lại ở từng task.
- Không sinh thêm các file báo cáo (`*_REPORT.md`, `STRUCTURE.md`) trừ khi được yêu cầu rõ.

## 3. Verification & Git Workflow
- Luôn chạy `ansible-lint` và `ansible-playbook --syntax-check` sau khi sửa/viết code.
- Không tự ý `git commit` hoặc `git push` trừ khi chạy trong luồng tự động có chỉ định.
