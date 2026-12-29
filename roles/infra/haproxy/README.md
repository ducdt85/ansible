# Ansible Role: `infra/haproxy`

## Role Overview
This role installs, configures firewall rules for, and manages **HAProxy** on Linux servers (Debian/Ubuntu and RHEL/Rocky Linux). It is built as a shared infrastructure role intended to be invoked dynamically by other application or platform roles via `ansible.builtin.include_role`.

To allow multiple services (such as MinIO, Redis, Kubernetes API, or web applications) to share the same load balancer nodes without configuration collisions, this role sets up a systemd drop-in override that loads both `/etc/haproxy/haproxy.cfg` and all `.cfg` files located in `/etc/haproxy/conf.d/`.

Key features:
* **Combine Mode (`combine`):** Renders one or more Jinja2 templates into `/etc/haproxy/conf.d/` while preserving the existing `/etc/haproxy/haproxy.cfg` and rules managed by other roles.
* **Overwrite Mode (`overwrite`):** Creates a backup of `/etc/haproxy/haproxy.cfg` and replaces it directly with a single custom template.
* **Service Cleanup:** Deletes specific `.cfg` files from `/etc/haproxy/conf.d/` when decommissioning a service.
* **Zero-Downtime Validation:** Validates the combined configuration (`haproxy -c -f ...`) before triggering a service reload.
* **Idempotent Execution Guard:** Uses a host-level fact (`_haproxy_base_initialized`) to ensure package installation and systemd drop-in setup execute only once per host, even when the role is included multiple times in a single play.

## Requirements
* Ansible `2.14` or higher.
* Supported target operating systems: Ubuntu 22.04/24.04, Debian 12, RHEL/Rocky Linux 8/9.
* Root or `sudo` privileges on target hosts.

## Dependencies
This role delegates package installation and firewall management to existing base roles via `ansible.builtin.include_role`:
* `roles/base/pkg_install`: Installs the `haproxy` package via `pkg_install_list`.
* `roles/base/firewall`: Opens or closes firewall ports via `firewall_base_ports` when `haproxy_firewall_ports` is provided.

## Role Variables

| Variable | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `haproxy_service_name` | `string` | `"haproxy"` | Name of the HAProxy systemd service. |
| `haproxy_service_state` | `string` | `"started"` | Desired runtime state of the HAProxy service. |
| `haproxy_service_enabled` | `boolean` | `true` | Controls whether HAProxy starts automatically on boot. |
| `haproxy_packages` | `list` | `["haproxy"]` | List of packages passed to `base/pkg_install` (`pkg_install_list`). |
| `haproxy_config_dir` | `string` | `"/etc/haproxy"` | Root configuration directory for HAProxy. |
| `haproxy_main_config_file` | `string` | `"/etc/haproxy/haproxy.cfg"` | Path to the primary HAProxy configuration file. |
| `haproxy_confd_dir` | `string` | `"/etc/haproxy/conf.d"` | Directory storing modular `.cfg` configuration files. |
| `haproxy_config_mode` | `string` | `"combine"` | Configuration strategy: `"combine"` or `"overwrite"`. |
| `haproxy_ensure_base_config` | `boolean` | `true` | Deploys a default `haproxy.cfg` if none exists on the host when running in `"combine"` mode. |
| `haproxy_overwrite_template` | `string` | `"haproxy.cfg.j2"` | Template path used to replace `haproxy.cfg` when `haproxy_config_mode` is `"overwrite"`. |
| `haproxy_overwrite_backup` | `boolean` | `true` | Creates a timestamped backup of `haproxy.cfg` before overwriting it in `"overwrite"` mode. |
| `haproxy_combine_configs` | `list` | `[]` | List of dictionaries (`src`, `dest_name`) rendered into `conf.d` in `"combine"` mode. |
| `haproxy_remove_configs` | `list` | `[]` | List of filenames inside `conf.d` to remove. |
| `haproxy_pkg_install_role` | `string` | `"base/pkg_install"` | Role path invoked to install packages. |
| `haproxy_firewall_role` | `string` | `"base/firewall"` | Role path invoked to manage firewall rules. |
| `haproxy_firewall_ports` | `list` | `[]` | List of firewall port definitions forwarded to `base/firewall` (`firewall_base_ports`). |
| `haproxy_global_maxconn` | `integer` | `4096` | Default `maxconn` setting in the built-in `haproxy.cfg.j2`. |
| `haproxy_defaults_timeout_connect` | `string` | `"5s"` | Default `timeout connect` value in the built-in `haproxy.cfg.j2`. |
| `haproxy_defaults_timeout_client` | `string` | `"50s"` | Default `timeout client` value in the built-in `haproxy.cfg.j2`. |
| `haproxy_defaults_timeout_server` | `string` | `"50s"` | Default `timeout server` value in the built-in `haproxy.cfg.j2`. |

## Example Usage

### 1. Combine Mode: Adding Multiple Modular Templates Alongside Existing Config
Invoke `infra/haproxy` from an application role (e.g., `roles/apps/minio`) to add frontend/backend snippets into `/etc/haproxy/conf.d/` and open the required firewall ports without modifying the existing `/etc/haproxy/haproxy.cfg`:

```yaml
- name: Configure HAProxy load balancing for MinIO
  ansible.builtin.include_role:
    name: infra/haproxy
  vars:
    haproxy_config_mode: "combine"
    haproxy_combine_configs:
      - src: "{{ role_path }}/templates/haproxy_minio_api.cfg.j2"
        dest_name: "20-minio-api.cfg"
      - src: "{{ role_path }}/templates/haproxy_minio_console.cfg.j2"
        dest_name: "21-minio-console.cfg"
    haproxy_firewall_ports:
      - port: 9000
        proto: tcp
        state: enabled
      - port: 9001
        proto: tcp
        state: enabled
```

### 2. Overwrite Mode: Replacing the Entire `haproxy.cfg`
Use `overwrite` mode when a single master template manages the entire HAProxy configuration on dedicated load balancer nodes (automatically backing up the previous `haproxy.cfg`):

```yaml
- name: Deploy standalone HAProxy configuration
  ansible.builtin.include_role:
    name: infra/haproxy
  vars:
    haproxy_config_mode: "overwrite"
    haproxy_overwrite_template: "{{ role_path }}/templates/full_haproxy.cfg.j2"
    haproxy_overwrite_backup: true
    haproxy_firewall_ports:
      - port: 80
        proto: tcp
        state: enabled
      - port: 443
        proto: tcp
        state: enabled
```

### 3. Cleanup Mode: Removing Service Configuration During Uninstall
Invoke `infra/haproxy` during a service teardown workflow to remove specific `.cfg` files from `conf.d` and close their firewall ports while leaving other services on the load balancer unaffected:

```yaml
- name: Remove MinIO rules from HAProxy
  ansible.builtin.include_role:
    name: infra/haproxy
  vars:
    haproxy_config_mode: "combine"
    haproxy_combine_configs: []
    haproxy_remove_configs:
      - "20-minio-api.cfg"
      - "21-minio-console.cfg"
    haproxy_firewall_ports:
      - port: 9000
        proto: tcp
        state: disabled
      - port: 9001
        proto: tcp
        state: disabled
```
