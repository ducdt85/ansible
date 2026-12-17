#!/usr/bin/env bash
set -euo pipefail

PROMPT_FILE="fix-ansible-role-rabbitmq.md"
ISSUE_TITLE="fix-ansible-role-rabbitmq"
ISSUE_LABEL="todo"

# Kiểm tra file tồn tại và không rỗng
if [[ ! -s "$PROMPT_FILE" ]]; then
  echo "Lỗi: Không tìm thấy file '$PROMPT_FILE' hoặc file đang trống." >&2
  exit 1
fi

# Tạo GitHub Issue lấy nội dung trực tiếp từ file Markdown
gh issue create \
  --title "$ISSUE_TITLE" \
  --label "$ISSUE_LABEL" \
  --body-file "$PROMPT_FILE"
