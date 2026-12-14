# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**ITLabVN Ansible Infrastructure Automation** - Production-ready, cross-platform Ansible automation for deploying and managing a complete web application stack (web servers, databases, monitoring, load balancers, and Kubernetes).

- **Ansible Version**: 2.15+ (tested with 2.15.13, Docker image uses Ansible 14.7.0)
- **Python Version**: 3.10+ (Docker uses 3.14)
- **Supported Platforms**: Debian/Ubuntu, RHEL/Rocky/AlmaLinux/Fedora, SUSE/openSUSE, Arch Linux

## Key Commands

### Development & Testing

```bash
# Install dependencies
pip install ansible-core==2.15.*
ansible-galaxy collection install -r requirements.yml

# Syntax check (run on control node with TTY)
ansible-playbook --syntax-check playbooks/*.yml

# Linting
pip install ansible-lint yamllint
ansible-lint .
yamllint .

# Inventory validation
ansible-inventory -i inventories/production/hosts --list

# List all tasks
ansible-playbook -i inventories/production/hosts playbooks/site.yml --list-tasks

# Dry run (check mode)
ansible-playbook -i inventories/production/hosts playbooks/site.yml --check --diff --ask-vault-pass

# Run specific tags
ansible-playbook -i inventories/production/hosts playbooks/site.yml --tags common,webserver,database --ask-vault-pass
```

### Deployment

```bash
# Full stack deployment (production)
ansible-playbook -i inventories/production/hosts playbooks/site.yml --ask-vault-pass

# Web deployment only
ansible-playbook -i inventories/production/hosts playbooks/deploy-web.yml --tags deploy --ask-vault-pass

# Database only
ansible-playbook -i inventories/production/hosts playbooks/configure-db.yml --ask-vault-pass

# Staging environment
ansible-playbook -i inventories/staging/hosts playbooks/site.yml --ask-vault-pass
```

### Docker-based Development

```bash
# Build and start container
./ansible-docker.sh up

# Enter container shell
./ansible-docker.sh shell

# Run playbook inside container
./ansible-docker.sh run -i inventories/staging/hosts playbooks/kubernetes.yml \
  -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy" \
  --vault-password-file .vault_pass

# Configure shell alias
./ansible-docker.sh alias
source ~/.bashrc
```

### Authentication Methods

Since the SSH key at `/home/supercoach/.ssh/id_ed25519` may not be available on all servers, you can use:

**Method 1: Password-based authentication** (works with any server)
```bash
ansible-playbook -i inventories/staging/hosts playbooks/kubernetes.yml \
  -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy" \
  --vault-password-file .vault_pass
```

**Method 2: SSH key authentication** (if key is authorized on target)
```bash
# Ensure key is authorized on each target server:
# ssh-copy-id -i /home/supercoach/.ssh/id_ed25519.pub autodeploy@192.168.56.21

ansible-playbook -i inventories/staging/hosts playbooks/kubernetes.yml \
  --vault-password-file .vault_pass  # No -e needed if key is authorized
```

**Method 3: Inside Docker container** (SSH key already mounted)
```bash
# The ansible-docker.sh already mounts SSH dir:
# -v "${SSH_DIR}:/root/.ssh:ro,z"

./ansible-docker.sh run -i inventories/staging/hosts playbooks/kubernetes.yml \
  --vault-password-file .vault_pass
```

### Vault Management

```bash
# Create vault file
ansible-vault create group_vars/vault.yml

# Edit vault
ansible-vault edit group_vars/vault.yml

# View vault
ansible-vault view group_vars/vault.yml

# Encrypt existing file
ansible-vault encrypt group_vars/production.yml

# Decrypt for editing
ansible-vault decrypt group_vars/production.yml
```

## Architecture

### Directory Structure

```
├── ansible.cfg                 # Ansible configuration
├── requirements.yml            # Galaxy collections
├── vault.yml                   # Encrypted secrets (gitignored)
├── vault.yml.disabled          # Disabled vault placeholder
├── .vault_pass                 # Vault password file (gitignored)
├── ansible-docker.sh           # Docker manager script
├── Dockerfile                  # Container image
├── inventories/
│   ├── production/hosts        # Production inventory
│   └── staging/hosts           # Staging inventory
├── group_vars/
│   ├── all.yml                 # Global defaults
│   ├── production.yml          # Production overrides
│   ├── staging.yml             # Staging overrides
│   └── vault.example.yml       # Vault template
├── playbooks/
│   ├── site.yml                # Full stack deployment
│   ├── deploy-web.yml          # Web application only
│   ├── configure-db.yml        # Database configuration
│   ├── kubernetes.yml          # K8s cluster deployment
│   └── k8s_promtheus.yml       # K8s Prometheus (empty/placeholder)
├── roles/
│   ├── common/                 # Baseline (ALL hosts)
│   ├── control_panel/          # K8s control plane bootstrap
│   ├── install/                # Full K8s cluster installation
│   ├── prerequisites/          # Node prerequisite tasks
│   ├── verify/                 # Cluster health verification
│   ├── worker_join/            # Worker node joining
│   ├── webserver/              # Nginx + PHP-FPM
│   ├── database/               # PostgreSQL / MySQL
│   ├── monitoring/             # Prometheus + Grafana + Node Exporter
│   ├── loadbalancer/           # HAProxy
│   ├── kubernetes/             # K8s cluster (modular sub-roles)
│   └── helm_base/              # Helm chart deployment base
├── filter_plugins/             # Custom Jinja2 filters
├── library/                    # Custom modules
├── module_utils/               # Shared module utilities
├── templates/                  # Global templates
├── files/                      # Static files
└── docs/                       # Documentation
```

### Role Architecture (Function-Based Organization)

Each role now has a single responsibility:

**`roles/kubernetes/prerequisites/`** - Node prerequisite tasks:
- `tasks/setup.yml` - Distribution facts, timezone, kubelet config
- `tasks/packages.yml` - Package installation entry point
- `tasks/sysctl.yml` - Kernel parameter tuning
- `tasks/containerd.yml` - Containerd CRI configuration
- `tasks/firewall.yml` - Firewall port opening
- `tasks/kubelet.yml` - Kubelet configuration

**`roles/kubernetes/install/`** - Full cluster installation:
- `tasks/setup.yml` - Common setup
- `tasks/packages.yml` - Package installation
- `tasks/sysctl.yml` - Kernel parameters
- `tasks/containerd.yml` - Containerd runtime
- `tasks/firewall.yml` - Firewall configuration
- `tasks/kubelet.yml` - Kubelet setup
- `tasks/control_plane/init.yml` - Bootstrap + kubeadm init
- `tasks/control_plane/join_token.yml` - Join token management
- `tasks/control_plane/kubeconfig.yml` - kubeconfig setup
- `tasks/control_plane/labels_taints.yml` - Labels and taints
- `tasks/control_plane/upload_config.yml` - kubeadm config upload
- `tasks/workers/join.yml` - Worker node join
- `tasks/workers/labels_taints.yml` - Worker labeling
- `tasks/cni/deploy.yml` - CNI plugin deployment
- `tasks/addons/main.yml` - Addon deployment

**`roles/kubernetes/verify/`** - Cluster verification:
- `tasks/main.yml` - API server health, node count, Ready check, system pods, summary

**`roles/kubernetes/worker_join/`** - Worker node joining:
- `tasks/join.yml` - Worker join logic
- `tasks/labels_taints.yml` - Worker labeling/tainting

**`roles/kubernetes/control_panel/`** - Control plane bootstrap:
- Consolidated tasks for K8s control plane initialization

### Variable Hierarchy (Precedence)

1. Role `defaults/` (lowest)
2. Role `vars/`
3. `group_vars/all.yml`
4. `group_vars/{env}.yml` (production.yml, staging.yml)
5. `host_vars/{host}.yml`
6. Inventory vars
7. `--extra-vars` CLI (highest)

### Key Global Variables (group_vars/all.yml)

```yaml
environment: "production"
timezone: "UTC"
locale_lang: "en_US.UTF-8"
ssh_permit_root_login: "no"
ssh_password_authentication: "no"
fail2ban_enabled: true
firewall_default_incoming: "deny"
firewall_default_outgoing: "allow"
firewall_allowed_ports:
  - "22/tcp"
  - "80/tcp"
  - "443/tcp"
sysctl_network_tuning: true
sysctl_memory_tuning: true
prometheus_scrape_interval: "15s"
prometheus_retention_days: 30
```

### Cross-Platform Variable Pattern

Each role's `vars/main.yml` contains distribution family mappings:

```yaml
# Example from webserver/vars/main.yml
php_packages:
  Debian:
    - "php{{ php_version }}-fpm"
    - "php{{ php_version }}-cli"
  RedHat:
    - "php{{ php_version }}-php-fpm"
  Suse:
    - "php{{ php_version }}-fpm"
  Archlinux:
    - "php"
    - "php-fpm"

service_names:
  nginx:
    Debian: "nginx"
    RedHat: "nginx"
  php_fpm:
    Debian: "php{{ php_version }}-fpm"
    RedHat: "php{{ php_version }}-php-fpm"
```

OS-specific task files (`Debian.yml`, `RedHat.yml`, etc.) handle package installation using these mappings. Common tasks use resolved variables like `{{ php_packages[distribution_family] }}`.

### Important Files

#### ansible.cfg
- Inventory: `inventories/production/hosts`
- Roles path: roles
- SSH: ControlMaster, pipelining enabled
- Become: sudo to root by default
- Fact caching: JSON file in `.ansible/facts`

#### requirements.yml Collections
- `kubernetes.core`
- `ansible.posix`
- `community.general` (>=8.0.0)
- `community.crypto` (>=2.0.0)
- `community.docker` (>=3.0.0)
- `community.postgresql` (>=3.0.0)
- `community.mysql` (>=5.0.0)
- `prometheus.prometheus` (0.30.2)

### Inventory Groups (production/hosts)

| Group | Purpose |
|-------|---------|
| `k8s_control_plane` | K8s control plane nodes (3) |
| `k8s_workers` | K8s worker nodes (3) |
| `k8s_cluster` | All K8s nodes (children) |
| `webservers` | Nginx + PHP-FPM hosts |
| `databases` | PostgreSQL/MySQL hosts |
| `observability` | Prometheus/Grafana host |
| `proxies` | HAProxy load balancers |
| `production` | All groups combined |

### Security Features

- **Ansible Vault** for all secrets (`group_vars/vault.yml`)
- **SSH Hardening**: root login disabled, password auth disabled
- **Firewall**: Default deny incoming, allow outgoing (ufw/firewalld/nftables auto-detect)
- **Fail2ban**: SSH, nginx, bot protection
- **SSL/TLS**: Modern ciphers, TLS 1.2+, HSTS
- **no_log**: Sensitive tasks (passwords, API keys)
- **host_key_checking**: Enabled by default

### Testing Strategy

#### Local Validation (no target hosts needed)
```bash
# YAML syntax - all files
python3 -c "
import yaml, os, sys
errors = 0
for root, dirs, files in os.walk('.'):
    for f in files:
        if f.endswith(('.yml', '.yaml')):
            try:
                yaml.safe_load(open(os.path.join(root, f)))
            except Exception as e:
                print(f'ERROR {os.path.join(root, f)}: {e}')
                errors += 1
sys.exit(errors)
"

# Inventory structure
ansible-inventory -i inventories/production/hosts --list
```

#### With Target Hosts
```bash
# 1. Syntax check
ansible-playbook --syntax-check playbooks/site.yml

# 2. Dry run
ansible-playbook -i inventories/production/hosts playbooks/site.yml --check --diff --ask-vault-pass

# 3. Selective execution
ansible-playbook -i inventories/production/hosts playbooks/site.yml --tags common --check --diff --ask-vault-pass

# 4. Idempotency test (run twice, verify changed=0)
ansible-playbook -i inventories/production/hosts playbooks/site.yml --ask-vault-pass
ansible-playbook -i inventories/production/hosts playbooks/site.yml --ask-vault-pass
```

#### Molecule (Recommended CI)
Not yet configured. See `docs/TESTING_REPORT.md` for recommended `molecule.yml` with 4-platform matrix (Ubuntu 24.04, Rocky 9, openSUSE Leap 15.5, Arch).

### Common Tasks

#### Adding a New Host
1. Add to appropriate inventory file (`inventories/production/hosts` or `staging/hosts`)
2. Run playbook - automatically configured based on group membership

#### Changing PHP Version
Edit `group_vars/production.yml` or `group_vars/staging.yml`:
```yaml
php_version: "8.3"
```

#### Switching Database Engine
Set in group_vars or inventory:
```yaml
db_engine: "postgresql"  # or "mysql"
```

#### Custom SSL Certificates
```yaml
ssl_provider: "custom"
ssl_cert_source: "files/example.com.crt"
ssl_key_source: "files/example.com.key"
```

### Troubleshooting

| Issue | Resolution |
|-------|------------|
| SSH connection failed | `ansible all -i inventories/production/hosts -m ping` |
| Package install fails | Check distro detection: `ansible all -m setup -a "filter=ansible_distribution*"` |
| Vault decryption fails | Verify password: `ansible-vault view group_vars/vault.yml` |
| Service won't start | Check logs: `journalctl -u nginx -u php8.3-fpm -f` |

### Documentation References

- `README.md` - Complete project documentation
- `docs/ANSIBLE_AUDIT.md` - Full audit findings
- `docs/CROSS_PLATFORM_COMPATIBILITY.md` - Platform support matrix
- `docs/REFACTORING_REPORT.md` - Refactoring history
- `docs/TESTING_REPORT.md` - Testing procedures and results

### Git Workflow

```bash
# Check status
git status

# View recent commits
git log --oneline -10

# Commit with attribution (required)
git commit -m "Your message

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

### Important Notes

- **Vault files** (`vault.yml`, `.vault_pass`) are gitignored - never commit secrets
- **Docker container** runs as root with host network for SSH access to targets
- **Ansible 2.15+** required for `result_format = yaml` and other modern features
- **Cross-platform**: Always test on target distribution family before production
- **Idempotency**: All tasks designed to be idempotent; use handlers for service restarts
- **Container runtime**: The kubernetes role supports multiple runtimes (containerd, Docker, CRI-O). If containerd isn't the active runtime on target hosts:
  - Handlers (`Restart containerd`) will be ignored gracefully (added `ignore_errors: true`)
  - Tasks (`Enable/start containerd`, `Wait for CRI socket`, `Verify CRI ready`) will be skipped if containerd isn't present
  - Set `container_runtime: "docker"` or `container_runtime: "cri-o"` in `group_vars` to use a different runtime
  - The role variables (`service_names.containerd`, `containerd_service`) are still defined per-distribution but will not be applied if the runtime differs
- **SELinux**: On RHEL/SUSE, may require boolean adjustments or set permissive mode