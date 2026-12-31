# How to write best prompt for AI

## Prompt for write code by using skills
```bash
@ansible-role-helm-builder Tạo role `roles/k8s/<app_name>` và playbook `playbooks/k8s/<app_name>.yml`.

### 1. Thông số Chart & Hệ thống
- **Chart**: `<repo_name>` | `<repo_url>` | `<chart_ref>` | `<version>`
- **Namespace**: `<namespace>`
- **Workload đợi sẵn sàng**: `<Deployment/StatefulSet/DaemonSet>` (tên: `<workload_name>`) | **Webhook**: `<Có (tên service) / Không>`

### 2. Custom Resources & Cấu hình (nếu có)
- **CRDs/CRs**: `<Kind1>`, `<Kind2>` (nếu rỗng -> bỏ qua bước tạo CR trong `configure.yml`)
- **Biến đặc thù trong `defaults/main.yml`**:
  - `<app_name>_<var_1>`: `<default_value>`
  - `<app_name>_values`: `<các key quan trọng cần set sẵn trong values>`

### 3. Quy tắc thực thi bắt buộc (Tối ưu token)
1. **Khởi tạo**: Copy trực tiếp từ thư mục `templates/` của skill và `roles/k8s/metallb` (chỉ đọc `metallb` nếu cần đối chiếu style, **tuyệt đối không** đọc `roles/base/helm`).
2. **Schema**: Nếu có CRs ở Mục 2, chạy `kubectl explain <kind>.spec` (hoặc kiểm tra CRD trong chart) **trước** khi viết file `.j2`.
3. **Chất lượng**: Chạy `ansible-playbook --syntax-check` và `ansible-lint --offline` ở bước cuối, tự sửa sạch toàn bộ lỗi/cảnh báo trước khi kết thúc.
```

Example
```bash
@ansible-role-helm-builder Tạo role `roles/k8s/ingress_nginx` và playbook `playbooks/k8s/ingress_nginx.yml`.

### 1. Thông số Chart & Hệ thống
- **Chart**: `ingress-nginx` | `https://kubernetes.github.io/ingress-nginx` | `ingress-nginx/ingress-nginx` | `4.11.3`
- **Namespace**: `ingress-nginx`
- **Workload đợi sẵn sàng**: `Deployment` (tên: `ingress-nginx-controller`) | **Webhook**: `Có (ingress-nginx-controller-admission)`

### 2. Custom Resources & Cấu hình (nếu có)
- **CRDs/CRs**: Không
- **Biến đặc thù trong `defaults/main.yml`**:
  - `ingress_nginx_service_type`: `LoadBalancer`
  - `ingress_nginx_is_default_class`: `true`
  - `ingress_nginx_values`: map `controller.service.type` và `controller.ingressClassResource.default` vào values.

### 3. Quy tắc thực thi bắt buộc (Tối ưu token)
1. **Khởi tạo**: Copy trực tiếp từ thư mục `templates/` của skill và `roles/k8s/metallb` (chỉ đọc `metallb` nếu cần đối chiếu style, **tuyệt đối không** đọc `roles/base/helm`).
2. **Schema**: Nếu có CRs ở Mục 2, chạy `kubectl explain <kind>.spec` (hoặc kiểm tra CRD trong chart) **trước** khi viết file `.j2`.
3. **Chất lượng**: Chạy `ansible-playbook --syntax-check` và `ansible-lint --offline` ở bước cuối, tự sửa sạch toàn bộ lỗi/cảnh báo trước khi kết thúc.
```

## Prompt for fix error 
```bash
# => Ép Claude Code nạp sẵn đúng file cần sửa để giải quyết lỗi trong 1 lần gọi duy nhất, đồng thời cấm quét thư mục, chạy lệnh thử hay đọc file ngoài phạm vi để cắt tối đa số vòng gửi system prompt nặng nề sang DeepSeek
Fix error in @roles/k8s/longhorn/tasks/main.yml (and @roles/k8s/longhorn/defaults/main.yml if needed).
Rules: Do NOT run Glob/LS/Bash or read skills/other roles. Edit files directly with minimal diff. Keep idempotent.

Cmd: <paste exact ansible-playbook / helm commands>

Err: <paste only the failing task + traceback/stderr, ~20-50 lines>

Output: 1-line root cause only after editing. 
# => (Ép AI sửa thẳng file trước, sau đó chỉ chốt đúng 1 dòng nguyên nhân lỗi và không in lại code hay giải thích dài dòng, giúp tránh bị tính tiền 2 lần cho phần output tokens)
```
