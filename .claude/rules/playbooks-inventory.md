---
paths:
  - "playbooks/**/*"
  - "inventories/**/*"
---
- Playbook chỉ điều phối (`roles:` hoặc `import_playbook:`), không viết task trực tiếp trong playbook.
- Khi cần xem mẫu biến cluster, chỉ đọc `inventories/staging/group_vars/` (không cần đọc cả 11 file trong `host_vars/` trừ khi sửa cấu hình riêng từng node).
