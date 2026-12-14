# Common Role

Baseline configuration applied to **all hosts**.

## What it does

- Creates deploy user with sudo access
- Hardens SSH (key-only auth, disables root login)
- Configures firewall (UFW/nftables/firewalld by distro)
- Sets up fail2ban for brute-force protection
- Tunes kernel params via sysctl
- Configures chrony for time sync
- Sets up logrotate

## Run standalone

```bash
ansible-playbook -i inventories/production/hosts playbooks/common.yml
```

## Variables

See `defaults/main.yml` — override in `group_vars/all.yml` or per-environment.