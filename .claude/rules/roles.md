---
paths:
  - "roles/**/*"
---
- Tham khảo mẫu cấu trúc role chuẩn tại `roles/kafka` hoặc `roles/rabbitmq` (`preflight.yml`, `install.yml`, `configure.yml`, `service.yml`, `verify.yml`).
- Biến mặc định đặt tại `defaults/main.yml` với prefix `<role_name>_`.
- Khai báo `dependencies` trong `meta/main.yml` nếu role phụ thuộc base role.
