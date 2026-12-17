cd /home/supercoach/github/ansible

gh issue create \
  --title "kube_prometheus_stack" \
  --label "todo" \
  --body "$(cat <<'EOF'
## 1. Vai trò (Role)
Bạn là một **Senior Platform/DevOps Engineer** có chuyên môn sâu về Kubernetes, Observability Stack (Prometheus, Grafana, Loki, Fluent Bit) và tự động hóa hạ tầng với Ansible chuẩn production.

## 2. Nhiệm vụ (Task)
Thiết kế kiến trúc thư mục và viết trọn bộ mã nguồn Ansible (`playbooks`, `roles`, `tasks`, `templates`, `defaults`/`vars`) để triển khai và vận hành **kube-prometheus-stack** trên cụm Kubernetes production. 

Giải pháp cần đáp ứng:
- Hỗ trợ tùy biến sâu Helm values thông qua Jinja2 templates.
- Bật/tắt linh hoạt qua feature flags cho các add-on: **HolmesGPT**, **Grafana Loki + Fluent Bit**.
- Tích hợp object storage **MinIO** (cho Thanos/Mimir long-term metrics, Loki chunks hoặc backup nếu được cấu hình).

## 3. Bối cảnh & Dữ liệu đầu vào (Context & Input)
- **Mục tiêu:** Chuẩn hóa quy trình triển khai hệ thống giám sát/logging tập trung cho team Platform/DevOps, dễ dàng quản lý cấu hình đa môi trường (`staging`/`prod`), tái sử dụng tối đa hạ tầng code sẵn có.
- **Tài nguyên sẵn có bắt buộc tái sử dụng:**
  - `pkg_install`: Cài đặt các gói phụ thuộc trên bastion/control node (ví dụ: `python3-kubernetes`, `helm`, `kubectl`...).
  - `helm_base`: Quản lý Helm repository và thực thi cài đặt/nâng cấp Helm chart.
  - `firewall_base`: Cấu hình mở cổng tường lửa trên các node/load balancer khi cần thiết.
- **Dữ liệu kỹ thuật bổ sung từ hệ thống hiện tại:**

```yaml
# [DÁN DỮ LIỆU THẬT TẠI ĐÂY NẾU CÓ]
# - Cấu trúc thư mục repo Ansible hiện tại
# - File defaults/main.yml hoặc interface biến đầu vào của: pkg_install, helm_base, firewall_base
# - Phiên bản Kubernetes, Helm, chart kube-prometheus-stack
# - Danh sách port cần mở (NodePort, Webhook, Prometheus/Alertmanager/Grafana Ingress...)
```

## 4. Ràng buộc kỹ thuật & Nguyên tắc thiết kế (Constraints)

### 4.1. Ansible Best Practices
- Sử dụng 100% FQCN (`ansible.builtin.*`, `kubernetes.core.*`).
- Đảm bảo tính lũy đẳng (**idempotency**), đặt tên task rõ ràng theo chuẩn `<Component> | <Action>`.
- Phân tách rạch ròi `defaults/main.yml` (cấu hình mặc định, feature flags) và `vars/main.yml` (hằng số nội bộ).
- Hạn chế tối đa `shell`/`command`; bắt buộc gắn `no_log: true` cho mọi task xử lý secret, token hoặc credentials.

### 4.2. Nguyên tắc DRY (Don't Repeat Yourself)
- Gom toàn bộ logic triển khai Helm chart chung về `helm_base` hoặc task wrapper dùng chung.
- Quản lý việc bật/tắt các thành phần mở rộng (`enable_holmesgpt`, `enable_loki_stack`, `enable_minio_backend`) thông qua biến cờ (feature flags) kết hợp `include_role` / `import_role` hoặc block điều kiện.

### 4.3. Tính trung thực & An toàn dữ liệu
- Tuyệt đối **không tự suy diễn** interface/tên biến bên trong của `pkg_install`, `helm_base`, `firewall_base` nếu chưa được cung cấp ở Mục 3. Nếu thiếu thông tin, hãy đánh dấu rõ nhãn **`[CẦN XÁC NHẬN]`** và viết lớp adapter/wrapper minh họa cách gọi.
- Tuyệt đối **không hardcode** mật khẩu, S3 keys, token hay domain/IP thật (sử dụng biến chuẩn Ansible Vault `vault_*` và ví dụ placeholder).

## 5. Định dạng đầu ra (Output Format)
Trình bày câu trả lời theo đúng 4 phần sau:

1. **Cây thư mục dự án (Directory Tree):** Thể hiện rõ cách tổ chức `inventories/production/`, `playbooks/`, và `roles/`.
2. **Mã nguồn chi tiết từng file trọng yếu:**
   - Playbook chính (`playbooks/deploy_observability.yml`) và file biến mẫu (`group_vars/all/observability.yml`, `vault.yml.example`).
   - Cấu trúc role chính (ví dụ `roles/k8s_observability/`) bao gồm `defaults/main.yml`, `tasks/main.yml`, và các file task con cho từng thành phần.
   - Các template Jinja2 (`.yaml.j2`) sinh Helm values động cho `kube-prometheus-stack`, `Loki/Fluent Bit`, `HolmesGPT` và cấu hình secret kết nối `MinIO`.
3. **Danh sách điểm `[CẦN XÁC NHẬN]` & Lưu ý Production:** Liệt kê các biến interface cần đối chiếu với 3 role có sẵn và các rủi ro vận hành (storage retention, resource limits, CRD upgrade).
4. **Hướng dẫn vận hành (Runbook ngắn gọn):** Các câu lệnh mẫu để chạy kiểm tra (`--syntax-check`, `--check --diff`), triển khai theo tag (`--tags`), và kiểm tra trạng thái sau deploy trên cụm Kubernetes.
EOF
)"


# Kiểm tra lại danh sách Todo
gh issue list --label "todo"

# Đổi nhãn cho Issue #1 (thay số 1 bằng số Issue nếu khác)
gh issue edit 1 --remove-label "in-progress" --add-label "todo"

# Check if the claude process is currently running
ps aux | grep -E "daily_role_worker|claude" | grep -v grep

# Specifically, check the final result status and whether your subagent ran:
jq '{is_error, subtype, total_cost_usd, num_turns, result}' /home/supercoach/github/ansible/logs/claude_worker/issue_*.json

# Xóa cache nhận diện model cũ của Claude Code trên terminal:bash
rm -rf ~/.claude/statsig ~/.claude/.credentials.json


