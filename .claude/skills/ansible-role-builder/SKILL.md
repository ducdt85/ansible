---
name: ansible-role-builder
description: Build production-ready, cross-platform Ansible roles following ITLabVN conventions (keepalived-style)
---

# Ansible Role Builder Skill

This skill defines the standard for creating new Ansible roles in the ITLabVN repository, based on the `roles/keepalived/` reference implementation.

## Role Structure (Required)

```
roles/<role_name>/
├── defaults/
│   └── main.yml          # Default variables (lowest precedence)
├── handlers/
│   └── main.yml          # Service reload/restart handlers
├── meta/
│   └── main.yml          # Galaxy metadata + dependencies (pkg_install, firewall_base)
├── tasks/
│   ├── main.yml          # Orchestration: imports with tags
│   ├── configure.yml     # Config deployment, sysctl, directories
│   ├── install.yml       # (Optional) Binary/source installation
│   ├── service.yml       # (Optional) Service management
│   └── verify.yml        # Post-deployment health checks
├── templates/
│   ├── <config>.j2       # Jinja2 templates with validation
│   └── <config>.j2
└── vars/
    └── main.yml          # OS-specific variable mappings (optional)
```

## Variable Conventions (`defaults/main.yml`)

| Category | Prefix | Example |
|----------|--------|---------|
| Service | `<role>_service_` | `keepalived_service_name`, `keepalived_service_state` |
| Paths | `<role>_<path>_path` | `keepalived_config_path`, `keepalived_bin_path` |
| Tuning | `<role>_sysctl_` | `keepalived_sysctl_nonlocal_bind` |
| Feature flags | `<role>_<feature>_enabled` | `keepalived_check_script_enabled` |
| Computed | `_<role>_<derived>` | `_keepalived_vip_prefix` (private, underscore prefix) |

**Rules:**
- All variables in `defaults/main.yml` with sensible defaults
- Override in `group_vars/<group>.yml` or `host_vars/<host>.yml`
- Sensitive values (passwords) reference vault: `{{ vault_xxx | default('dev_default') }}`
- Private computed vars start with `_`

## Task File Conventions

### `tasks/main.yml` — Orchestration Only
```yaml
- name: Configure <Role> settings
  ansible.builtin.import_tasks: configure.yml
  tags: [config, <role>_config]

- name: Manage <Role> service
  ansible.builtin.import_tasks: service.yml
  tags: [service, <role>_service]

- name: Verify <Role> deployment
  ansible.builtin.import_tasks: verify.yml
  tags: [verify, <role>_verify]
```

### `tasks/configure.yml` — Configuration
```yaml
- name: Apply kernel parameters
  ansible.posix.sysctl:
    name: net.ipv4.ip_nonlocal_bind
    value: "1"
    state: present
    reload: true
  when: <role>_sysctl_... | bool

- name: Ensure config directory exists
  ansible.builtin.file:
    path: "{{ <role>_config_path | dirname }}"
    state: directory
    mode: "0755"

- name: Deploy <Role> configuration
  ansible.builtin.template:
    src: <role>.conf.j2
    dest: "{{ <role>_config_path }}"
    validate: "{{ <role>_bin_path }} -t -f %s"
    mode: "0640"
  notify: Reload <role>
```

### Handlers (`handlers/main.yml`)
```yaml
- name: Reload <role>
  ansible.builtin.service:
    name: "{{ <role>_service_name }}"
    state: reloaded
```

### Meta Dependencies (`meta/main.yml`)
```yaml
dependencies:
  - role: pkg_install
    vars:
      pkg_install_list:
        - <package1>
        - <package2>
    tags: [install, <role>_install]

  - role: firewall_base
    vars:
      firewall_base_ports:
        - port: <port>
          proto: tcp
    when: <role>_firewall_ports | default([]) | length > 0
    tags: [firewall, <role>_firewall]
```

## Template Conventions

- Use `{{ ansible_managed }}` header comment
- All variables have `| default()` fallbacks
- Conditional blocks with `{% if var | default(false) | bool %}`
- Loops with `{% for item in list %}`
- Validation via service binary in task: `validate: "{{ bin_path }} -t -f %s"`

## Playbook Pattern (`playbooks/<role>.yml`)

```yaml
---
- name: Configure <Role> cluster
  hosts: <inventory_group>
  become: true
  gather_facts: true

  pre_tasks:
    - name: Verify supported OS family
      ansible.builtin.assert:
        that:
          - ansible_facts['os_family'] in ['Debian', 'RedHat', 'Suse']
        fail_msg: "Unsupported OS family: {{ ansible_facts['os_family'] }}"
        quiet: true
      tags: [always]

  roles:
    - role: <role_name>
```

## Inventory Variable Files

**Group vars:** `inventories/<env>/group_vars/<role_group>.yml`
- All non-sensitive configuration
- Reference vault for secrets: `var: "{{ vault_var | default('dev') }}"`

**Host vars:** `inventories/<env>/host_vars/<host>.yml`
- Per-host overrides (e.g., `keepalived_state: MASTER`, `priority: 101`)

## Cross-Platform Package Handling

Use `pkg_install` role dependency with `pkg_install_list` for common packages.
OS-specific packages go in `pkg_install_debian`, `pkg_install_redhat`, `pkg_install_suse` via group_vars.

## Testing Checklist

```bash
# 1. Syntax check
ansible-playbook --syntax-check playbooks/<role>.yml

# 2. Lint (if available)
ansible-lint roles/<role>/
yamllint roles/<role>/

# 3. Dry-run (check mode)
ansible-playbook -i inventories/staging/hosts playbooks/<role>.yml --check --diff \
  -e "ansible_ssh_pass=xxx ansible_become_pass=xxx" --vault-password-file .vault_pass

# 4. Selective tags
ansible-playbook -i inventories/staging/hosts playbooks/<role>.yml --tags config,verify \
  -e "ansible_ssh_pass=xxx ansible_become_pass=xxx" --vault-password-file .vault_pass

# 5. Idempotency (run twice, verify changed=0)
ansible-playbook -i inventories/staging/hosts playbooks/<role>.yml \
  -e "ansible_ssh_pass=xxx ansible_become_pass=xxx" --vault-password-file .vault_pass
ansible-playbook -i inventories/staging/hosts playbooks/<role>.yml \
  -e "ansible_ssh_pass=xxx ansible_become_pass=xxx" --vault-password-file .vault_pass
```

## Invocation

When creating a new role, follow this skill's structure exactly. Use `roles/keepalived/` as the living reference for any ambiguity.