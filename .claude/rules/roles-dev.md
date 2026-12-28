---
paths:
  - "roles/**/*"
---
- Tham khảo cấu trúc chuẩn từ `roles/kafka` hoặc `roles/rabbitmq` (có `preflight.yml`, `install.yml`, `configure.yml`, `service.yml`, `verify.yml`).
- Mọi biến mặc định đặt ở `defaults/main.yml` với prefix tên role (ví dụ: `<role_name>_version`).
- Biến nội bộ không cho user ghi đè đặt ở `vars/main.yml`.
- Luôn khai báo `dependencies` trong `meta/main.yml` nếu role phụ thuộc base role.
