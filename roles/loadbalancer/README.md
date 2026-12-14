# Loadbalancer Role

Deploys **HAProxy** for HTTP/TCP load balancing.

## What it does

- Installs HAProxy (distro-specific)
- Configures frontends/backends from inventory
- Enables health checks and stats page
- Supports SSL termination

## Run standalone

```bash
ansible-playbook -i inventories/production/hosts playbooks/loadbalancer.yml
```

## Access

- Stats page: `http://<host>:8404/stats` (user/pass from vault)

## Variables

See `defaults/main.yml` — key vars: `haproxy_frontends`, `haproxy_backends`, `stats_enabled`.