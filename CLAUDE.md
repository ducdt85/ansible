# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**ITLabVN Ansible Infrastructure Automation** — a collection of cross-platform Ansible roles and playbooks for Linux servers and Kubernetes clusters: baseline hardening, reverse proxy/web stack, databases, monitoring, HA load balancing, Kubernetes provisioning, messaging (RabbitMQ, Kafka, Redis Sentinel), object storage (MinIO), Keepalived HA, and Helm-based cluster add-ons / observability (kube-prometheus-stack).

- **Ansible**: core 2.15+ (Docker image uses `ansible==14.7.0`)
- **Python**: 3.10+ (Docker uses 3.14)
- **Supported OS families**: Debian/Ubuntu, RedHat (RHEL/Rocky/Alma/Fedora), Suse/openSUSE, plus partial Arch Linux support in older roles

## Key Commands

### Local validation (no target hosts)

```bash
# Install collections
ansible-galaxy collection install -r requirements.yml

# Syntax check a playbook
ansible-playbook --syntax-check playbooks/rabbitmq.yml

# Lint
ansible-lint roles/<role>/
yamllint roles/<role>/

# Inventory listing / validation
ansible-inventory -i inventories/staging/hosts --list
ansible-inventory -i inventories/production/hosts --list

# List tasks
ansible-playbook -i inventories/staging/hosts playbooks/kubernetes_setup.yml --list-tasks

# YAML syntax of every file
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
```

### Running playbooks (staging)

`ansible.cfg` defaults `inventory = inventories/staging/hosts`. Target hosts use password auth in staging (`autodeploy`), so pass credentials with `-e` and the vault password file:

```bash
ansible-playbook -i inventories/staging/hosts playbooks/rabbitmq.yml -Dv \
  -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy" \
  --vault-password-file .vault_pass

# Dry run / check mode
ansible-playbook -i inventories/staging/hosts playbooks/rabbitmq.yml --check --diff \
  -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy" \
  --vault-password-file .vault_pass
```

Alternatively use SSH key auth if `/home/supercoach/.ssh/id_ed25519` (or `/root/.ssh/id_ed25519` inside Docker) is authorized on the targets.

### Docker-based execution

```bash
./ansible-docker.sh {build|up|down|restart|shell|run|status|logs|alias|clean}
./ansible-docker.sh up
./ansible-docker.sh shell
./ansible-docker.sh run -i inventories/staging/hosts playbooks/kubernetes_setup.yml \
  -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy" --vault-password-file .vault_pass
./ansible-docker.sh alias   # adds `alias ansible-playbook='docker exec -it itlabvn-ansible ansible-playbook'`
```

The container runs as root, uses host networking, and mounts `~/.ssh` read-only into `/root/.ssh`.

### Vault management

Secrets live in encrypted inventory-scoped vault files:
- `inventories/<env>/group_vars/vault.yml`
- `group_vars/vault.example.yml` is the template (root `group_vars/vault.yml` is not the active vault file)

```bash
ansible-vault view inventories/staging/group_vars/vault.yml --vault-password-file .vault_pass
ansible-vault edit inventories/staging/group_vars/vault.yml --vault-password-file .vault_pass
ansible-vault encrypt <file>
```

Never print or commit decrypted vault contents. `.vault_pass` exists in the repo root (currently tracked in git — treat it as sensitive).

### Idempotency testing

Run the same playbook twice against staging and confirm the second run reports `changed=0` before considering a role complete.

## Architecture

### Playbooks → hosts → roles

| Playbook | Hosts group | Role(s) |
|---|---|---|
| `site.yml` | `all`, `webservers`, `databases`, `observability`, `proxies` | `common`, `webserver`, `database`, `monitoring`, `loadbalancer` |
| `configure-db.yml` | `databases` | `database` |
| `deploy-web.yml` | `webservers` | `webserver` |
| `loadbalancer.yml` | `loadbalancers` | `loadbalancer` |
| `keepalived.yml` | `loadbalancers` | `keepalived` |
| `kubernetes_setup.yml` | `k8s_cluster` | `kubernetes` |
| `kubernetes_etcd_backup.yml` | first `k8s_masters` host | inline tasks |
| `kubernetes_restore_etcd.yml` | `k8s_masters` | inline tasks |
| `kubernetes_upgrade.yml` | `k8s_cluster` / `k8s_masters` / `k8s_workers` | inline multi-phase tasks |
| `kubernetes_reset.yml` | `k8s_cluster` | inline tasks (requires `-e confirm_reset=yes`) |
| `k8s_deploy_by_helm.yml` | `k8s_deployer` | `helm_base` (per-chart loop) |
| `k8s_metallb.yml` | `localhost` | `k8s_metallb` (uses kubeconfig) |
| `k8s_promtheus.yml` | — | empty placeholder |
| `minio.yml` | `minio_cluster` | `minio` |
| `rabbitmq.yml` | `rabbitmq` | `rabbitmq` |
| `redis_sentinel.yml` | `redis_sentinel` | `redis_sentinel` |
| `kafka.yml` | `kafka` | `kafka` |

Note: `k8s_deployer` and Helm-based roles (`kube_prometheus_stack`) assume a control node with an existing kubeconfig; they are not wired into the production inventory yet.

### Roles

**Foundation roles (reused as role dependencies):**
- `pkg_install` — cross-platform package installation via `pkg_install_list` + OS-specific lists (`pkg_install_debian`, `pkg_install_redhat`, `pkg_install_suse`).
- `firewall_base` — opens ports via `firewall_base_ports` (firewalld on RedHat, ufw on Debian).
- `helm_base` — reusable Helm release lifecycle (repo/chart/values/template, `present`/`absent`, wait/verify). Driven by `helm_base_*` variables.

**Application / infrastructure roles:**
- `common` — baseline for all hosts: SSH hardening, NTP/chrony, sysctl, fail2ban, logrotate, firewall (ufw/firewalld/nftables), deploy user.
- `webserver` — Nginx + PHP-FPM, SSL, rate limiting, security headers, app deployment.
- `database` — PostgreSQL / MySQL (engine via `db_engine`), replication.
- `monitoring` — Prometheus + Alertmanager + Grafana + Node Exporter (Docker Compose).
- `loadbalancer` — HAProxy or Nginx mode.
- `keepalived` — VRRP HA (reference implementation for role conventions).
- `kubernetes` — single modular role; see below.
- `k8s_metallb` — MetalLB via Helm.
- `kube_prometheus_stack` — Helm chart values template with feature flags (Loki/Fluent Bit, HolmesGPT, MinIO).
- `minio` — distributed MinIO cluster (storage, systemd, firewall).
- `rabbitmq` — standalone or cluster (auto-detected from inventory group) with management plugin.
- `redis_sentinel` — standalone or master-replica + Sentinel HA.
- `kafka` — standalone or KRaft cluster, systemd.

**`roles/kubernetes` internal structure** (single role, not sub-roles):
- `tasks/main.yml` orchestrates: `common/main.yml` (all nodes) → `control_plane/main.yml` (if `'k8s_masters' in group_names`) → `worker/main.yml` (if `'k8s_workers' in group_names`) → `addons/main.yml` + `verify.yml` (only first `k8s_masters` host).
- `tasks/common/`: `os_debian.yml`, `os_redhat.yml`, `system.yml`, `containerd.yml`, `kubernetes.yml`.
- `tasks/control_plane/`: `init.yml`, `join.yml`, `kubeconfig.yml`, `cni.yml` (CNI selectable via `k8s_cni_plugin`: flannel/calico/cilium).
- `tasks/worker/join.yml`.
- `tasks/addons/`: `metrics_server.yml`, `nginx_ingress.yml`, `cert_manager.yml`, `metallb.yml`, `longhorn.yml`, `etcd_backup.yml` — toggled by the `k8s_addons` dict in `defaults/main.yml`.
- Key vars live in `roles/kubernetes/defaults/main.yml` (`k8s_version`, `k8s_patch_version`, `k8s_control_plane_endpoint`, `k8s_cni_plugin`, `k8s_addons`, etc.). Note: `inventories/staging/group_vars/k8s_cluster.yml` still contains an older variable set (`kubernetes_version`, `cni`, `control_plane_endpoint`) that does not match the current role defaults — verify variable names before running.

### Role conventions (authoritative: `.claude/skills/ansible-role-builder/SKILL.md`)

Every new role follows the `keepalived`-style layout: `defaults/main.yml`, `handlers/main.yml`, `meta/main.yml` (dependencies on `pkg_install` and `firewall_base`), `tasks/{main,configure,install,service,verify}.yml`, `templates/*.j2`, optional `vars/main.yml`.

- `tasks/main.yml` is orchestration only: `ansible.builtin.import_tasks` with tags (`config`, `service`, `verify`, plus role-prefixed tags).
- Variable prefixes: `<role>_service_*`, `<role>_*_path`, `<role>_sysctl_*`, feature flags `<role>_*_enabled`; private computed vars use `_<role>_*`.
- Use 100% FQCN (`ansible.builtin.*`, `ansible.posix.*`, `kubernetes.core.*`).
- Templates include `{{ ansible_managed }}`, `| default()` fallbacks, and `validate:` on config templates where the service supports it.
- Secrets referenced via `{{ vault_* | default(...) }}` and `no_log: true` on secret tasks.
- OS-specific task files (`Debian.yml`, `RedHat.yml`, `Suse.yml`, `Archlinux.yml`) are selected from `ansible_facts['os_family']` or `ansible_distribution`; shared values in `vars/main.yml` are keyed by distribution family.

### Inventories and variable locations

`inventories/production/hosts` is INI format; `inventories/staging/hosts` is YAML format.

- **Production groups**: `k8s_masters`, `k8s_workers`, `k8s_cluster`, `webservers`, `databases`, `observability`, `proxies`, `production`.
- **Staging groups**: all of the above plus `loadbalancers`, `minio_cluster`, `redis_sentinel`, `rabbitmq`, `kafka`, under a `staging` parent group.
- Inventory-adjacent vars: `inventories/<env>/group_vars/<group>.yml` and `inventories/<env>/host_vars/<host>.yml` (staging has per-role group vars and host vars; production has `k8s_cluster.yml` and `vault.yml`).
- Global defaults: `group_vars/all.yml`; environment overrides: `group_vars/production.yml`, `group_vars/staging.yml`.

Precedence: role `defaults/` < role `vars/` < root `group_vars/` < inventory `group_vars/` / `host_vars/` < `-e` extra vars.

### ansible.cfg highlights

- Default inventory is **staging**; `roles_path = roles`; `host_key_checking = False`; private key `/root/.ssh/id_ed25519`.
- `become = True`, sudo to root, no become password prompt.
- `result_format = yaml`, `stdout_callback = default`, `profile_tasks` enabled.
- Fact caching to `.ansible/facts` (JSON, 1 day TTL), `gathering = smart`, `forks = 20`.
- `library`, `filter_plugins`, and `module_utils` are configured in `ansible.cfg` but those directories do not exist in the repo.
- SSH multiplexing via ControlMaster, pipelining enabled, `ssh_transfer_method = smart`.

### Collections (`requirements.yml`)

`kubernetes.core`, `ansible.posix` (>=1.5.4), `community.general` (>=9.0.0), `community.crypto` (>=2.0.0), `community.docker` (>=3.0.0), `community.postgresql` (>=3.0.0), `community.mysql` (>=5.0.0), `prometheus.prometheus` (0.30.2).

## Role-development automation and review tooling

This repo has a semi-automated role-creation pipeline:

- `scripts/daily_role_worker.sh` — cron-driven worker (run from repo root). Reads GitHub issues labeled `todo` (max 3/day), creates branch `feat/role-<snake_case_title>` from `master`, runs `claude -p` headless with a strict prompt (build role via the `ansible-role-builder` skill, self-heal through lint/runtime failures, then mandatory independent review), and only opens a PR if all gates pass: the `ansible-reviewer` subagent was invoked, its output contains `REVIEW_PASSED`, and files exist under `roles/<role>/`. Labels transition `todo` → `in-progress` → `in-review` / `failed`. Logs go to `logs/claude_worker/`.
- `todolist/create_issue.sh` and `todolist/fix-ansible-role-rabbitmq.md` — create a prompted GitHub issue from a markdown spec.
- `.claude/skills/ansible-role-builder/SKILL.md` — required structure, variable/task/template/playbook conventions and testing checklist for new roles.
- `.claude/agents/ansible-reviewer.md` — independent reviewer subagent: checks idempotency (`changed_when`/`creates`, avoid raw `shell`/`command`), security (no hardcoded secrets, file modes `0600`/`0640`), variables in `defaults/main.yml`, and runs `ansible-lint`; reports `[CRITICAL]`/`[MINOR]` and must end with `REVIEW_PASSED` when there are no critical issues.

When creating or modifying roles, follow the `ansible-role-builder` skill and mirror existing roles (`keepalived`, `rabbitmq`, `redis_sentinel`, `kafka`) rather than restating conventions ad hoc.

## Important notes and gotchas

- `group_vars/all.yml` sets `ssh_password_authentication: "yes"` (older docs claim `"no"`); staging relies on password authentication (`autodeploy`).
- `playbooks/k8s_promtheus.yml` is an empty placeholder.
- `group_vars/vault.example.yml` documents vault variable names; actual encrypted values live under `inventories/<env>/group_vars/vault.yml`.
- `playbooks/k8s_deploy_by_helm.yml` passes `helm_*` variable names (e.g. `helm_release_name`) to `helm_base`, while `roles/helm_base/defaults/main.yml` defines `helm_base_*` names — check this mismatch before using it.
- `kube_prometheus_stack` role currently has no playbook wiring it in.
- Several add-on playbooks/roles (`helm_base`, `kube_prometheus_stack`, `k8s_metallb`) expect a kubeconfig on the control node (`hosts: localhost` or `k8s_deployer`) rather than running on cluster nodes.
- Molecule is not configured; validation is lint + `--check --diff` + idempotent runs against the staging inventory.
- `Note.md` and `DAILY.md` contain local working notes / prompt templates (some in Vietnamese); `PROXY_AI.md` documents the local 9router/Claude proxy setup used by the worker script.
