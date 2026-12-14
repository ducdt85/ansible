# Ansible Infrastructure Automation

Production-ready, cross-platform Ansible automation for deploying and managing a complete web application stack.

## 🏗️ Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                      ANSIBLE CONTROL NODE                       │
├─────────────────────────────────────────────────────────────────┤
│  playbooks/                                                     │
│  ├── site.yml          # Full stack deployment                  │
│  ├── deploy-web.yml    # Web application only                   │
│  └── configure-db.yml  # Database configuration                 │
├─────────────────────────────────────────────────────────────────┤
│  roles/                                                         │
│  ├── common/         # Baseline (ALL hosts)                     │
│  ├── webserver/      # Nginx + PHP-FPM                          │
│  ├── database/       # PostgreSQL / MySQL                       │
│  ├── monitoring/     # Prometheus + Grafana + Node Exporter     │
│  └── loadbalancer/   # HAProxy                                  │
├─────────────────────────────────────────────────────────────────┤
│  inventories/                                                   │
│  ├── production/hosts                                           │
│  └── staging/hosts                                              │
├─────────────────────────────────────────────────────────────────┤
│  group_vars/                                                    │
│  ├── all.yml          # Global defaults                         │
│  ├── production.yml   # Production overrides                    │
│  ├── staging.yml      # Staging overrides                       │
│  └── vault.yml        # Encrypted secrets (ansible-vault)       │
└─────────────────────────────────────────────────────────────────┘
```

## ✨ Features

- **Cross-platform**: Debian/Ubuntu, RHEL/Rocky/AlmaLinux/Fedora, SUSE/openSUSE, Arch Linux
- **Role-based**: Modular, reusable roles with clear dependencies
- **Environment-aware**: Separate inventories and variables for production/staging
- **Secure**: Ansible Vault for secrets, SSH hardening, firewall management
- **Observable**: Prometheus + Grafana + Node Exporter + Alertmanager
- **Idempotent**: Safe to run multiple times
- **Validated**: Configuration validation before service reloads

## 📦 Supported Distributions

| Family | Distributions |
|--------|--------------|
| **Debian** | Ubuntu 22.04/24.04, Debian 12, Linux Mint |
| **RedHat** | RHEL 9, Rocky 9, AlmaLinux 9, Fedora 39/40, Oracle Linux 9 |
| **SUSE** | openSUSE Leap 15.5, SLES 15 |
| **Arch** | Arch Linux, Manjaro |

## 🚀 Quick Start

### Prerequisites

```bash
# Install Ansible and required collections
pip install ansible-core==2.15.*
ansible-galaxy collection install -r requirements.yml

# Or install via system package manager
# Ubuntu/Debian: apt install ansible
# RHEL/Fedora: dnf install ansible
# Arch: pacman -S ansible
```

### 1. Configure Inventory

```bash
# Copy and edit inventory for your environment
cp -r inventories/production inventories/myenv
vim inventories/myenv/hosts
```

### 2. Set Up Secrets (Ansible Vault)

```bash
# Create vault file
ansible-vault create group_vars/vault.yml

# Add sensitive variables:
# db_password: "secure-password"
# grafana_admin_password: "admin-password"
# letsencrypt_email: "admin@example.com"
# haproxy_stats_password: "stats-password"
# deploy_ssh_keys:
#   - "ssh-ed25519 AAAA... user@host"
```

### 3. Deploy

```bash
# Full stack deployment (production)
ansible-playbook -i inventories/production/hosts playbooks/site.yml --ask-vault-pass

# Web deployment only
ansible-playbook -i inventories/production/hosts playbooks/deploy-web.yml --tags deploy --ask-vault-pass

# Database only
ansible-playbook -i inventories/production/hosts playbooks/configure-db.yml --ask-vault-pass

# Staging environment
ansible-playbook -i inventories/staging/hosts playbooks/site.yml --ask-vault-pass

# Dry run (check mode)
ansible-playbook -i inventories/production/hosts playbooks/site.yml --check --diff --ask-vault-pass
```

## 🎯 Tags for Selective Execution

```bash
# Run only common baseline
ansible-playbook -i inventories/production/hosts playbooks/site.yml --tags common

# Run only webserver (nginx + php-fpm)
ansible-playbook -i inventories/production/hosts playbooks/site.yml --tags webserver

# Run only deployment tasks
ansible-playbook -i inventories/production/hosts playbooks/deploy-web.yml --tags deploy

# Run only SSL configuration
ansible-playbook -i inventories/production/hosts playbooks/site.yml --tags ssl

# Run only verification
ansible-playbook -i inventories/production/hosts playbooks/site.yml --tags verify
```

## 🔧 Variable Hierarchy (Precedence)

```
1. Role defaults/           (lowest)
2. Role vars/
3. group_vars/all.yml
4. group_vars/{env}.yml     (production.yml, staging.yml)
5. host_vars/{host}.yml
6. Inventory vars
7. --extra-vars (CLI)       (highest)
```

## 📁 Role Details

### common (Baseline for ALL hosts)
- Timezone, locale, NTP (chrony)
- SSH hardening
- Firewall (ufw/firewalld/nftables auto-detect)
- Kernel tuning (sysctl)
- Deploy user with SSH keys
- Fail2ban intrusion prevention
- Log rotation

### webserver (Nginx + PHP-FPM)
- Nginx with rate limiting, security headers
- PHP-FPM with OPcache, tuned pools
- Application deployment (composer, Laravel helpers)
- SSL via Let's Encrypt or custom certs
- Log rotation
- Health verification

### database (PostgreSQL / MySQL)
- PostgreSQL 16 / MySQL 8.0
- Replication support (sync/async)
- Application database/user creation
- Performance tuning
- Cross-platform package management

### monitoring (Prometheus + Grafana)
- Prometheus with alerting rules
- Grafana with auto-provisioned datasources
- Node Exporter on all hosts
- Optional Alertmanager
- Docker-based deployment

### loadbalancer (HAProxy)
- HTTP/HTTPS termination
- Stats page with IP restriction
- Health checks for backends
- SSL redirect
- Round-robin load balancing

## 🔐 Security Features

- **Ansible Vault** for all secrets
- **SSH hardening**: root login disabled, password auth disabled
- **Firewall**: Default deny incoming, allow outgoing
- **Fail2ban**: SSH, nginx, bot protection
- **SSL/TLS**: Modern ciphers, TLS 1.2+, HSTS
- **no_log**: Sensitive tasks (passwords, API keys)
- **host_key_checking**: Enabled by default

## 🧪 Testing & Validation

```bash
# Syntax check
ansible-playbook --syntax-check playbooks/*.yml

# YAML linting
yamllint .

# Ansible linting
ansible-lint .

# Inventory validation
ansible-inventory -i inventories/production/hosts --list

# List all tasks
ansible-playbook -i inventories/production/hosts playbooks/site.yml --list-tasks

# Check mode (dry run)
ansible-playbook -i inventories/production/hosts playbooks/site.yml --check --diff

# Molecule testing (if configured)
molecule test
```

## 📋 Requirements

### Control Node
- Ansible >= 2.15
- Python >= 3.10
- SSH access to target hosts

### Target Hosts
- Python 3 (for Ansible modules)
- sudo privileges for deploy user
- Internet access (for package repositories)

### Collections (auto-installed via requirements.yml)
- community.general
- community.crypto
- community.docker
- community.postgresql
- community.mysql
- prometheus.prometheus

## 📖 Customization

### Adding a New Host
1. Add to appropriate inventory file
2. Run playbook - automatically configured

### Changing PHP/Node Versions
Edit `group_vars/production.yml` or `group_vars/staging.yml`:
```yaml
php_version: "8.3"
```

### Database Engine
Set in group_vars or inventory:
```yaml
db_engine: "postgresql"  # or "mysql"
```

### Custom SSL Certificates
```yaml
ssl_provider: "custom"
ssl_cert_source: "files/example.com.crt"
ssl_key_source: "files/example.com.key"
```

## 📝 Best Practices Implemented

1. **Separation of concerns** - Roles for each service
2. **Environment isolation** - Separate inventories & group_vars
3. **Idempotency** - All tasks are idempotent
4. **Secrets management** - Ansible Vault
5. **Validation** - Config validation before reload
6. **Handlers** - Proper service restart/reload on changes
7. **Templates** - Jinja2 for all config files
8. **Documentation** - Inline comments in all files
9. **Cross-platform** - Distribution-aware variables
10. **Testing** - Check mode, linting, syntax validation

## 🐛 Troubleshooting

### Common Issues

**SSH connection failed:**
```bash
# Test connectivity
ansible all -i inventories/production/hosts -m ping

# Check SSH config
ssh -v user@host
```

**Package installation fails:**
```bash
# Check distribution detection
ansible all -i inventories/production/hosts -m setup -a "filter=ansible_distribution*"
```

**Vault decryption fails:**
```bash
# Verify vault password
ansible-vault view group_vars/vault.yml
```

**Service won't start:**
```bash
# Check logs on target
journalctl -u nginx -u php8.3-fpm -f
```

## 📚 Documentation

- [Ansible Documentation](https://docs.ansible.com/)
- [Ansible Best Practices](https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_best_practices.html)
- [Cross-platform Ansible](https://docs.ansible.com/ansible/latest/network/getting_started/network_differences.html)

## 📄 License

MIT License - see LICENSE file for details.

---

**Maintained by Platform Team** | **Ansible >= 2.15** | **Cross-platform: Debian, RedHat, SUSE, Arch**