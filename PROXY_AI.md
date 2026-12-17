0 20 * * * cd /home/supercoach/github/ansible && ./scripts/daily_role_worker.sh >> /var/log/claude-ansible.log 2>&1


## Setup 9router
```bash
mkdir ~/9router
vim ~/9router/docker-compose.yml
services:
  router:
    image: decolua/9router:latest
    ports: ["20128:20128"]
    volumes:
      - ./data:/app/data
      - ~/.claude:/root/.claude
    environment:
      HEADROOM_URL: http://compressor:8787
      INITIAL_PASSWORD: "123456"
      SERVICE_PASSWORD_PASSWORD: "Monoadmin"
  compressor:
    image: ghcr.io/chopratejas/headroom:latest

docker compose up -d
```

## Navigate Directly via URL

If the UI layout is stuck or cut off, you can open the main pages directly in your browser address bar:
• Providers (Add API Keys / OAuth): http://localhost:20128/dashboard/providers
• Endpoint / API Keys: http://localhost:20128/dashboard/endpoint
• Combos (Model Fallback): http://localhost:20128/dashboard/combos
• CLI Tools (Claude Code Setup): http://localhost:20128/dashboard/cli-tools


## Tạo một Combo cố định (ví dụ đặt tên là claude-default):
• Trên Dashboard 9Router (http://localhost:20128/dashboard/combos), tạo một Combo tên là claude-default và bỏ tất cả model bạn muốn dùng vào đó.
• Điền tên claude-default vào file ~/.claude/settings.json một lần duy nhất.
• Từ sau trở đi, mỗi lần thêm key mới hay đổi thứ tự model, bạn chỉ cần kéo thả trên giao diện Web Dashboard trong Combo claude-default là VS Code tự nhận, không bao giờ phải đụng vào file cấu hình nữa.

# Cài thêm Claude CLI vào trong container 
docker exec -it <ten_container_router> npm install -g @anthropic-ai/claude-code
=> http://localhost:20128/dashboard/cli-tools, thông báo sẽ biến mất và nút Apply sẽ hiện ra để tự động ghi vào file ~/.claude/settings.json đã mount của bạn.

# Check usage
http://localhost:20128/dashboard/usage

Với nhóm OAuth / Subscription (Kiro, Copilot, Claude, Codex, Antigravity)
Với nhóm API Key miễn phí (Gemini, NVIDIA NIM, Groq, OpenRouter, OpenCode Free)