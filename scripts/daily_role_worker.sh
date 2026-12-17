#!/usr/bin/env bash
set -euo pipefail

# Nạp đầy đủ PATH và biến môi trường (9Router, NVM, Claude, Local bin) cho Cron
export HOME="/home/supercoach"
export PATH="$HOME/.local/bin:$HOME/.nvm/versions/node/v24.14.1/bin:$HOME/9router/bin:/usr/local/bin:/usr/bin:/bin:$PATH"

# Nạp thêm biến môi trường từ .bashrc nếu có (bỏ qua lỗi nếu chạy non-interactive)
if [ -f "$HOME/.bashrc" ]; then
  set +u
  source "$HOME/.bashrc" >/dev/null 2>&1 || true
  set -u
fi


# ================= CẤU HÌNH =================
ROLES_PER_DAY=3
MAX_BUDGET=3.00          # Giới hạn USD tối đa cho mỗi role
MAX_TURNS=45             # Số vòng lặp tool tối đa cho mỗi role
BASE_BRANCH="master"
LOG_DIR="./logs/claude_worker"
# ============================================

mkdir -p "$LOG_DIR"

# Kiểm tra các công cụ bắt buộc
for cmd in gh jq git claude; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "[ERROR] Thiếu công cụ bắt buộc: $cmd" >&2
    exit 1
  fi
done

# Lấy danh sách các issue có nhãn 'todo'
ISSUES=$(gh issue list --label "todo" --limit "$ROLES_PER_DAY" --json number,title,body)
COUNT=$(echo "$ISSUES" | jq 'length')

if [ "$COUNT" -eq 0 ]; then
  echo "[INFO] Không có issue nào mang nhãn 'todo'. Kết thúc."
  exit 0
fi

echo "[INFO] Tìm thấy $COUNT roles cần xử lý hôm nay."

echo "$ISSUES" | jq -c '.[]' | while read -r issue; do
  NUM=$(echo "$issue" | jq -r '.number')
  TITLE=$(echo "$issue" | jq -r '.title')
  BODY=$(echo "$issue" | jq -r '.body')

  # Chuẩn hóa tên role theo chuẩn snake_case
  ROLE_NAME=$(echo "$TITLE" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/_/g; s/^_+|_+$//g')
  BRANCH="feat/role-${ROLE_NAME}"
  JSON_LOG="${LOG_DIR}/issue_${NUM}_$(date +%Y%m%d_%H%M%S).json"

  echo "============================================================"
  echo "[START] Issue #${NUM}: ${TITLE} -> roles/${ROLE_NAME}"
  echo "============================================================"

  # Cập nhật nhãn sang 'in-progress'
  gh issue edit "$NUM" --remove-label "todo" --add-label "in-progress" || true

  # Đưa repo về trạng thái sạch trên nhánh mới
  git reset --hard HEAD
  git clean -fd
  git checkout "$BASE_BRANCH"
  git pull origin "$BASE_BRANCH"
  git checkout -B "$BRANCH"

  # Định nghĩa PROMPT ép buộc chạy đủ 4 bước và gọi subagent
  PROMPT="Nhiệm vụ: Tạo và kiểm thử hoàn chỉnh Ansible role '${ROLE_NAME}' theo mô tả sau:
${BODY}

BẮT BUỘC TUÂN THỦ QUY TRÌNH 4 BƯỚC SAU (KHÔNG ĐƯỢC BỎ QUA BẤT KỲ BƯỚC NÀO):

Bước 1 - Xây dựng Role:
- Kích hoạt và tuân thủ quy chuẩn của skill 'ansible-role-builder'.
- Tham khảo các role hiện có trong thư mục 'roles/' để đồng bộ cấu trúc thư mục, cách đặt tên biến và tái sử dụng các role nền tảng (không viết lặp code).
- Viết đầy đủ: defaults/master.yml, tasks/, handlers/master.yml, templates/ (nếu có), meta/master.yml và playbook/kịch bản test.

Bước 2 - Chạy thử và Tự sửa lỗi (Self-Healing Loop):
- Chạy 'ansible-lint roles/${ROLE_NAME}' và thực thi chạy thử nghiệm thực tế (molecule test hoặc test playbook trên môi trường sandbox).
- Nếu phát sinh lỗi hoặc task không đạt tính idempotent (chạy lần 2 vẫn báo changed != 0), hãy đọc kỹ log lỗi, tự sửa code và chạy lại cho đến khi toàn bộ test PASS hoàn toàn.

Bước 3 - BẮT BUỘC Review độc lập qua Subagent:
- TUYỆT ĐỐI KHÔNG tự review code bằng context hiện tại.
- BẮT BUỘC gọi công cụ 'Agent' (với tham số subagent_type='ansible-reviewer') để giao toàn bộ thư mục 'roles/${ROLE_NAME}' cho subagent 'ansible-reviewer' kiểm tra độc lập.
- Nếu kết quả trả về từ subagent 'ansible-reviewer' có bất kỳ lỗi [CRITICAL] nào hoặc chưa có dòng 'REVIEW_PASSED', bạn PHẢI sửa toàn bộ các lỗi được chỉ ra, quay lại Bước 2 chạy lại test, và gọi lại tool 'Agent' (subagent_type='ansible-reviewer') để review lần nữa cho đến khi nhận được xác nhận 'REVIEW_PASSED'.

Bước 4 - Hoàn tất:
- Chỉ dừng lại khi Bước 2 đã PASS và Bước 3 đã nhận được 'REVIEW_PASSED' từ subagent 'ansible-reviewer'.
- Tuyệt đối KHÔNG tự chạy lệnh 'git commit' hay 'git push'."

  # Thực thi Claude Code Headless
  if claude -p "$PROMPT" \
      --permission-mode bypassPermissions \
      --max-turns "$MAX_TURNS" \
      --max-budget-usd "$MAX_BUDGET" \
      --output-format json > "$JSON_LOG"; then

    # Chốt chặn 1: Kiểm tra subagent 'ansible-reviewer' thực sự đã được gọi
    if ! grep -q '"subagent_type"[[:space:]]*:[[:space:]]*"ansible-reviewer"' "$JSON_LOG"; then
      echo "[FAIL] Issue #${NUM}: Claude chưa gọi subagent 'ansible-reviewer'. Hủy commit."
      gh issue edit "$NUM" --remove-label "in-progress" --add-label "failed" || true
      continue
    fi

    # Chốt chặn 2: Kiểm tra kết quả review có xác nhận REVIEW_PASSED
    if ! grep -q 'REVIEW_PASSED' "$JSON_LOG"; then
      echo "[FAIL] Issue #${NUM}: Chưa đạt 'REVIEW_PASSED' từ subagent. Hủy commit."
      gh issue edit "$NUM" --remove-label "in-progress" --add-label "failed" || true
      continue
    fi

    # Chốt chặn 3: Kiểm tra có thay đổi code thực tế trong thư mục roles/
    if [ -z "$(git status --porcelain "roles/${ROLE_NAME}")" ]; then
      echo "[FAIL] Issue #${NUM}: Không tìm thấy file mới trong roles/${ROLE_NAME}."
      gh issue edit "$NUM" --remove-label "in-progress" --add-label "failed" || true
      continue
    fi

    # Commit, Push và tạo Pull Request
    git add .
    git commit -m "feat(role): add ${ROLE_NAME} role (closes #${NUM})"
    git push -u origin "$BRANCH"

    gh pr create \
      --base "$BASE_BRANCH" \
      --head "$BRANCH" \
      --title "feat(role): ${TITLE}" \
      --body "Role \`${ROLE_NAME}\` được tạo tự động bởi Claude Code, đã vượt qua kiểm thử và được duyệt bởi subagent \`ansible-reviewer\` (\`REVIEW_PASSED\`).

Closes #${NUM}"

    gh issue edit "$NUM" --remove-label "in-progress" --add-label "in-review" || true
    echo "[SUCCESS] Đã tạo Pull Request cho Issue #${NUM} (${BRANCH})."
  else
    echo "[ERROR] Claude Code thoát với mã lỗi tại Issue #${NUM}. Xem log: ${JSON_LOG}"
    gh issue edit "$NUM" --remove-label "in-progress" --add-label "failed" || true
  fi
done
