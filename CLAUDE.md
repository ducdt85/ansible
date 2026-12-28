# Ansible Repository Rules

## 1. Base Roles (Bắt buộc tái sử dụng)
Không viết lại logic trùng lặp. Luôn gọi các base role sau khi cần:
- Cài gói OS: `include_role: name=pkg_install` (xem biến tại `roles/pkg_install/defaults/main.yml`).
- Cấu hình Firewall: `include_role: name=firewall_base` (xem biến tại `roles/firewall_base/defaults/main.yml`).
- Deploy Helm Chart: `include_role: name=helm_base` (xem biến tại `roles/helm_base/defaults/main.yml`).
- Base OS / SSH / NTP / Sysctl: Đã có sẵn trong `roles/common`.

## 2. Chuẩn Code & Cấu trúc Role
- Bắt buộc dùng **FQCN** (`ansible.builtin.*`, `community.general.*`).
- Mọi task `command`/`shell` phải idempotent (`creates`, `removes`, hoặc `changed_when`).
- Tách OS vars/tasks theo `{{ ansible_os_family }}.yml` (Debian, RedHat) thay vì lặp `when` ở từng task.
- **Không** tạo thêm file `README.md`, `STRUCTURE.md` hay file báo cáo trong `docs/` trừ khi được yêu cầu.

## 3. Quy tắc tiết kiệm Token khi tìm kiếm
- **KHÔNG** quét toàn bộ `roles/` hay `inventories/`. Chỉ đọc đúng role được chỉ định và tối đa 1 file mẫu từ `inventories/staging/group_vars/`.
- Luôn chạy `ansible-lint` và `ansible-playbook --syntax-check` trên file vừa sửa trước khi kết thúc.
