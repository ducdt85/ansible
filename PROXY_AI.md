## Setup 9router
```bash
mkdir ~/9router
vim ~/9router/docker-compose.yml
services:
  router:
    image: decolua/9router:latest
    ports: ["20128:20128"]
    volumes: ["./data:/app/data"]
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