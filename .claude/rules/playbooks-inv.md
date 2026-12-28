---
paths:
  - "playbooks/**/*"
  - "inventories/**/*"
---
- Playbook chỉ làm nhiệm vụ điều phối (`roles:` hoặc `import_playbook:`), không viết logic task trực tiếp trong playbook.
- Biến cấu hình chung đặt tại `group_vars/all.yml`, biến riêng từng cụm đặt tại `inventories/<env>/group_vars/`.
