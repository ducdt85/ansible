# Ansible Role: Keepalived

Installs and configures **Keepalived** for VRRP High Availability (Virtual IP failover) across Debian, RedHat, and SUSE-based Linux distributions.

## Features

* Cross-platform package installation via the shared `pkg_install` role dependency.
* Automatic `net.ipv4.ip_nonlocal_bind` sysctl tuning so services can bind to VIPs on `BACKUP` nodes.
* Supports both **Multicast** (default) and **Unicast** VRRP (for cloud or restricted networks).
* Built-in VRRP process health-checking script (`vrrp_script`) with configurable weights, intervals, and thresholds.
* Pre-deployment configuration syntax validation (`keepalived -t -f`) before reloading the service.
* Granular Ansible tags (`install`, `config`, `service`) for targeted execution.

---

## Requirements

* **Ansible**: `>= 2.15`
* **Collections**:
  * `ansible.posix` (required for `ansible.posix.sysctl`)

Install required collections:

```bash
ansible-galaxy collection install ansible.posix
```

## Dependencies

This role depends on the internal **`pkg_install`** role (defined in `meta/main.yml` under the `install` tag) to install:
* `keepalived`
* `psmisc` (provides `killall` for default process health checks)

---

## Role Variables

All variables are defined in `defaults/main.yml` and can be overridden in `group_vars`, `host_vars`, or playbook `vars`.

### Service & System Settings

| Variable | Default | Description |
| :--- | :--- | :--- |
| `keepalived_service_name` | `keepalived` | Name of the system service. |
| `keepalived_service_state` | `started` | Desired service state (`started`, `stopped`). |
| `keepalived_service_enabled` | `true` | Enable Keepalived service on boot. |
| `keepalived_config_path` | `/etc/keepalived/keepalived.conf` | Destination path for the Keepalived configuration file. |
| `keepalived_bin_path` | `/usr/sbin/keepalived` | Path to the Keepalived binary used for configuration validation. |
| `keepalived_sysctl_nonlocal_bind` | `true` | Set `net.ipv4.ip_nonlocal_bind=1` to allow binding to non-local VIPs. |

### Global & Notification Settings

| Variable | Default | Description |
| :--- | :--- | :--- |
| `keepalived_router_name` | `{{ inventory_hostname }}` | Identifier string (`router_id`) in `global_defs`. |
| `keepalived_script_user` | `root` | User account used to execute VRRP health-check scripts. |
| `keepalived_notification_email` | `[]` | List of recipient email addresses for state-change alerts. Empty disables alerts. |
| `keepalived_notification_email_from` | `keepalived@{{ ansible_fqdn }}` | Sender address for SMTP notifications. |
| `keepalived_smtp_server` | `127.0.0.1` | SMTP server IP/hostname used for notifications. |

### VRRP Instance Settings

| Variable | Default | Description |
| :--- | :--- | :--- |
| `keepalived_instance_name` | `VI_1` | Name of the `vrrp_instance` block. |
| `keepalived_state` | `BACKUP` | Initial VRRP state (`MASTER` or `BACKUP`). Override per host. |
| `keepalived_interface` | `{{ ansible_default_ipv4.interface }}` | Network interface bound to VRRP traffic and VIPs. |
| `keepalived_router_id` | `51` | Unique VRRP virtual router ID (`1`–`255`) shared across cluster peers. |
| `keepalived_priority` | `100` | Node election priority (e.g., `101` for `MASTER`, `100` for `BACKUP`). |
| `keepalived_advert_int` | `1` | VRRP advertisement interval in seconds. |
| `keepalived_nopreempt` | `false` | Prevent a recovered higher-priority `MASTER` from taking back the VIP. |
| `keepalived_auth_pass` | `ChangeMe` | VRRP `PASS` authentication string (automatically truncated to 8 characters). |
| `keepalived_vips` | `["192.168.1.100/24"]` | **Required.** Non-empty list of Virtual IP addresses in CIDR notation. |

### Unicast VRRP Settings (Optional)

| Variable | Default | Description |
| :--- | :--- | :--- |
| `keepalived_unicast_src_ip` | `{{ ansible_default_ipv4.address }}` | Local source IP for VRRP unicast packets. |
| `keepalived_unicast_peers` | `[]` | List of peer IP addresses. Leave empty to use standard multicast VRRP. |

### Health Check Script Settings

| Variable | Default | Description |
| :--- | :--- | :--- |
| `keepalived_check_script_enabled` | `true` | Enable or disable `vrrp_script` tracking. |
| `keepalived_check_script_name` | `chk_service` | Name of the `vrrp_script` block. |
| `keepalived_check_process` | `haproxy` | Process name checked by the default `killall -0` command. |
| `keepalived_check_script_cmd` | `/usr/bin/killall -0 {{ keepalived_check_process }}` | Full shell command executed to verify service health. |
| `keepalived_check_interval` | `2` | Interval in seconds between health checks. |
| `keepalived_check_timeout` | `2` | Timeout in seconds before a health check is considered failed. |
| `keepalived_check_weight` | `20` | Priority adjustment when the health check succeeds/fails. |
| `keepalived_check_fall` | `2` | Number of consecutive failures required to mark the script as `KO`. |
| `keepalived_check_rise` | `2` | Number of consecutive successes required to mark the script as `OK`. |

---

## Tags

| Tag | Description |
| :--- | :--- |
| `install` | Runs the `pkg_install` role dependency to install packages. |
| `config` / `keepalived_config` | Configures `sysctl`, renders `keepalived.conf`, validates syntax, and triggers reload. |
| `service` / `keepalived_service` | Ensures the `keepalived` service state and boot enablement. |

### Common Tag Commands

```bash
# Run full installation, configuration, and service management
ansible-playbook -i inventory.ini site.yml

# Update VIP/VRRP configuration only (skips package installation)
ansible-playbook -i inventory.ini site.yml --tags config

# Install packages only
ansible-playbook -i inventory.ini site.yml --tags install
```

---

## Example Playbooks

### 1. Standard On-Premise Cluster (Multicast)

**`inventory.ini`**
```ini
[loadbalancers]
lb-01 ansible_host=192.168.1.11 keepalived_state=MASTER keepalived_priority=101
lb-02 ansible_host=192.168.1.12 keepalived_state=BACKUP keepalived_priority=100
```

**`site.yml`**
```yaml
---
- name: Deploy Keepalived High Availability VIP
  hosts: loadbalancers
  become: true
  vars:
    keepalived_router_id: 51
    keepalived_auth_pass: "ProdVrrp"
    keepalived_check_process: "haproxy"
    keepalived_vips:
      - "192.168.1.100/24"

  roles:
    - role: keepalived
```

### 2. Cloud / Restricted Network Cluster (Unicast + Custom Health Check)

```yaml
---
- name: Deploy Keepalived with Unicast VRRP
  hosts: loadbalancers
  become: true
  vars:
    keepalived_router_id: 60
    keepalived_auth_pass: "CloudVIP"
    keepalived_nopreempt: true
    keepalived_vips:
      - "10.0.10.250/24"
    keepalived_unicast_peers: "{{ groups['loadbalancers'] | map('extract', hostvars, 'ansible_default_ipv4') | map(attribute='address') | difference([ansible_default_ipv4.address]) }}"
    keepalived_check_script_cmd: "/usr/bin/curl -sf http://127.0.0"

  roles:
    - role: keepalived
```

---

## License

MIT

## Author Information

Created and maintained by the **Platform Team** (Example Corp).
