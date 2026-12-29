# Ansible Role: `helm_base`

## Overview

`helm_base` is a standardized, reusable Ansible role designed to manage the full lifecycle (install, upgrade, and uninstall) of Helm releases on Kubernetes clusters across staging and production environments.

Instead of duplicating Helm tasks across separate service roles, `helm_base` provides a single, idempotent interface supporting:
- Helm repository registration (public or authenticated private repositories) and OCI registries.
- Version-pinned chart deployments with atomic rollbacks (`--atomic`) and readiness checks (`--wait`).
- Flexible values injection via inline YAML dictionaries, static values files, or dynamic Jinja2 templates (`.yaml.j2`).
- Automatic secret redaction (`no_log`) when sensitive keys are detected in inline values.
- Post-deployment Pod readiness verification.

---

## Requirements

### Control Node Requirements
- **Ansible:** `>= 2.14`
- **Helm CLI:** `>= 3.12` installed on the execution host (`localhost` or bastion)
- **Python Libraries:**
  - `kubernetes >= 24.2.0`
  - `PyYAML >= 6.0`
- **Ansible Collections:**
  - `kubernetes.core >= 2.4.0`

Install required collection and Python packages:
```bash
ansible-galaxy collection install kubernetes.core
pip install kubernetes PyYAML
```

### Target Cluster Access
- A valid `kubeconfig` file (via `helm_base_kubeconfig` or the `KUBECONFIG` environment variable) with sufficient RBAC permissions in the target namespace.

---

## Role Variables

All variables are defined in `defaults/main.yml` and prefixed with `helm_base_` to prevent namespace collisions.

| Variable | Default | Required | Description |
| :--- | :--- | :---: | :--- |
| `helm_base_release_name` | `""` | **Yes** | Name of the Helm release in Kubernetes. |
| `helm_base_namespace` | `"default"` | **Yes** | Target Kubernetes namespace for the release. |
| `helm_base_create_namespace` | `true` | No | Automatically create the namespace if it does not exist. |
| `helm_base_state` | `"present"` | No | Desired release state: `present` (install/upgrade) or `absent` (uninstall). |
| `helm_base_repo_name` | `""` | No | Local alias for the Helm chart repository (e.g., `bitnami`). |
| `helm_base_repo_url` | `""` | No | URL of the Helm chart repository. Leave empty for OCI or local charts. |
| `helm_base_repo_username` | `""` | No | Username for private Helm repositories (store in Ansible Vault). |
| `helm_base_repo_password` | `""` | No | Password/token for private Helm repositories (store in Ansible Vault). |
| `helm_base_update_repo_cache` | `true` | No | Run `helm repo update` before installing or upgrading. |
| `helm_base_chart_ref` | `""` | **Yes*** | Chart reference (e.g., `bitnami/mongodb`, `oci://...`, or local path). *Required when `state=present`. |
| `helm_base_chart_version` | `""` | No | Specific chart version to deploy. Pinning is strongly recommended for production. |
| `helm_base_kubeconfig` | `$KUBECONFIG` | No | Path to the kubeconfig file. Falls back to environment or default path if empty. |
| `helm_base_context` | `""` | No | Specific kubeconfig context to target. |
| `helm_base_values` | `{}` | No | Inline dictionary of Helm values passed directly to the release. |
| `helm_base_values_files` | `[]` | No | List of paths to static YAML values files on the controller. |
| `helm_base_values_template` | `""` | No | Path to a Jinja2 template (`.yaml.j2`) rendered dynamically before deployment. |
| `helm_base_atomic` | `true` | No | Roll back changes automatically if the installation or upgrade fails. |
| `helm_base_wait` | `true` | No | Wait until all Pods, PVCs, and Services are ready before marking the task successful. |
| `helm_base_wait_timeout` | `"10m0s"` | No | Maximum duration to wait for Kubernetes resources to become ready. |
| `helm_base_force` | `false` | No | Force resource updates through delete/recreate if needed. |
| `helm_base_cleanup_on_fail` | `true` | No | Allow deletion of new resources created during a failed upgrade. |
| `helm_base_skip_crds` | `false` | No | Skip Custom Resource Definitions (CRDs) during chart installation. |
| `helm_base_verify_pods` | `true` | No | Run a post-deploy check verifying all release Pods are in `Ready` state. |
| `helm_base_verify_retries` | `12` | No | Number of retry attempts for Pod readiness verification. |
| `helm_base_verify_delay` | `10` | No | Delay (in seconds) between Pod readiness checks. |

---

## Dependencies

- **Collection:** `kubernetes.core`

---

## Example Playbooks

### 1. Deploy MongoDB, Prometheus, and PostgreSQL via `include_role`

```yaml
---
- name: Deploy core Kubernetes platform services
  hosts: localhost
  connection: local
  gather_facts: false

  tasks:
    - name: Load and deploy MongoDB
      ansible.builtin.include_vars:
        file: vars/mongodb.yml
      tags: [mongodb]

    - name: Apply helm_base for MongoDB
      ansible.builtin.include_role:
        name: helm_base
      tags: [mongodb]

    - name: Load and deploy Prometheus Stack
      ansible.builtin.include_vars:
        file: vars/prometheus.yml
      tags: [prometheus]

    - name: Apply helm_base for Prometheus
      ansible.builtin.include_role:
        name: helm_base
      tags: [prometheus]

    - name: Load and deploy PostgreSQL
      ansible.builtin.include_vars:
        file: vars/postgresql.yml
      tags: [postgresql]

    - name: Apply helm_base for PostgreSQL
      ansible.builtin.include_role:
        name: helm_base
      tags: [postgresql]
```

### 2. Uninstall a Release

```yaml
- name: Remove MongoDB Helm release
  hosts: localhost
  connection: local
  gather_facts: false
  tasks:
    - name: Uninstall MongoDB
      ansible.builtin.include_role:
        name: helm_base
      vars:
        helm_base_release_name: "mongodb"
        helm_base_namespace: "database"
        helm_base_state: "absent"
```

---

## Notes

- **Secrets Management:** Never store plain-text credentials in `helm_base_values` or `helm_base_repo_password`. Always reference encrypted variables from **Ansible Vault** (e.g., `{{ vault_mongodb_root_password }}`).
- **Values Precedence:** When combining `helm_base_values_files`, `helm_base_values_template`, and `helm_base_values`, Helm applies `values_files` (including the rendered template) first, and `helm_base_values` overrides matching keys on top.
- **Pod Label Convention:** `helm_base_verify_pods` relies on the standard Kubernetes label `app.kubernetes.io/instance=<release_name>`. Set `helm_base_verify_pods: false` if deploying a legacy chart that does not follow standard Helm labeling.
