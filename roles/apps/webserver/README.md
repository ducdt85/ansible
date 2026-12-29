# Webserver Role

Deploys **Nginx + PHP-FPM** for web applications.

## What it does

- Installs Nginx and PHP-FPM (distro-specific packages)
- Configures virtual hosts with rate limiting & security headers
- Sets up PHP-FPM pools per site
- Manages SSL certificates (self-signed or Let's Encrypt)
- Configures log rotation

## Run standalone

```bash
ansible-playbook -i inventories/production/hosts playbooks/webserver.yml
```

## Variables

See `defaults/main.yml` — key vars: `webserver_sites`, `php_fpm_pools`, `ssl_enabled`.