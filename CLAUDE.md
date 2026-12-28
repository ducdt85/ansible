# Ansible Repository Rules & Base Role Interfaces

## 1. Core Principles (DRY & Best Practices)
- **Tái sử dụng Base Roles (Bắt buộc)**: Không tự viết task cài gói (`apt`/`dnf`/`package`), mở port (`ufw`/`firewalld`) hoặc deploy Helm (`kubernetes.core.helm`). Luôn dùng `ansible.builtin.include_role` với interface chuẩn ở Mục 2.
- **Base OS**: Cấu hình SSH, NTP, Sysctl, Users đã có sẵn trong `roles/common`.
- **FQCN**: Bắt buộc dùng Fully Qualified Collection Names (`ansible.builtin.*`, `community.general.*`, `kubernetes.core.*`).
- **Idempotency**: Mọi task `command`/`shell` bắt buộc có `creates`, `removes` hoặc `changed_when`.

## 2. Base Roles Cheat Sheet (Không cần đọc lại source các role này)

### A. `pkg_install` (Cài đặt OS packages)
```yaml
- name: Install required packages
  ansible.builtin.include_role:
    name: pkg_install
  vars:
    pkg_install_list: ["curl", "jq"]       # Gói chung mọi OS
    pkg_install_debian: ["apt-transport-https"] # Gói riêng Debian/Ubuntu
    pkg_install_redhat: ["yum-utils"]      # Gói riêng RHEL/Rocky/Alma/Fedora
    pkg_install_state: "present"           # present | latest | absent
```

### B. `firewall_base` (Mở port tường lửa)
```yaml
- name: Configure firewall ports
  ansible.builtin.include_role:
    name: firewall_base
  vars:
    firewall_base_ports:
      - port: 8080
        proto: tcp # Optional, mặc định 'tcp'
```

### C. `helm_base` (Triển khai Helm Chart chuẩn Production)
```yaml
- name: Deploy Helm chart
  ansible.builtin.include_role:
    name: helm_base
  vars:
    helm_base_release_name: "my-app"
    helm_base_namespace: "my-ns"
    helm_base_repo_name: "bitnami"         # Để trống nếu dùng OCI hoặc local chart
    helm_base_repo_url: "https://bitnami.com"
    helm_base_chart_ref: "bitnami/nginx"
    helm_base_chart_version: "18.1.0"      # Bắt buộc pin version cho production
    helm_base_values: {}                   # Dict inline
    helm_base_values_template: ""          # Đường dẫn file .j2 nếu dùng template
```

## 3. Quy chuẩn cấu trúc & Tiết kiệm Token
- **Cấu trúc Role mới**: Chỉ tạo các file cần thiết: `defaults/main.yml` (biến prefix `<role_name>_`), `tasks/main.yml` (tách thành `preflight.yml`, `install.yml`, `configure.yml`, `service.yml`, `verify.yml`), `handlers/main.yml`, `templates/`, `meta/main.yml`.
- **Tách OS**: Dùng `include_vars` / `include_tasks` theo `{{ ansible_os_family }}.yml` thay vì lặp `when` ở từng task.
- **Giới hạn phạm vi đọc**: **KHÔNG** quét toàn bộ `roles/` hay `inventories/`. Chỉ đọc đúng role đang thao tác và tối đa 1 file mẫu tại `inventories/staging/group_vars/`.
- **Không sinh file thừa**: Không tự tạo `README.md`, `STRUCTURE.md` hay báo cáo trong `docs/` trừ khi được yêu cầu.
- **Kiểm tra bắt buộc**: Luôn chạy `ansible-lint` và `ansible-playbook --syntax-check` trên file vừa sửa trước khi kết thúc.
