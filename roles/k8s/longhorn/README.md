# Ansible Role: `longhorn`

## Overview

`longhorn` installs and configures [Longhorn](https://longhorn.io/) on an existing Kubernetes cluster via the official Helm chart, providing distributed block storage for persistent volumes. After installation it can optionally apply `RecurringJob` custom resources for scheduled snapshots and backups.

The role delegates all Helm repository and chart lifecycle operations to the reusable `helm_base` role and applies Longhorn custom resources with the `kubernetes.core` collection. Every task is idempotent and safe to re-run.

---

## Requirements

### Control Node
- **Ansible:** `>= 2.15`
- **Helm CLI:** `>= 3.12`
- **Python Libraries:** `kubernetes >= 24.2.0`, `PyYAML >= 6.0`
- **Ansible Collections:** `kubernetes.core >= 2.4.0`

```bash
ansible-galaxy collection install -r requirements.yml
```

### Target Cluster
- A running Kubernetes cluster reachable via `kubeconfig`
  (`longhorn_kubeconfig` or `KUBECONFIG`).
- RBAC permissions to manage namespaces, Helm releases and `longhorn.io` CRDs.
- Every worker node prepared for Longhorn: `open-iscsi` installed and `iscsid`
  enabled, `nfs-utils`/`nfs-common` available for RWX volumes, and mount
  propagation (`mountPropagation: Bidirectional`) supported by the container
  runtime.

---

## Role Variables

All variables are prefixed with `longhorn_` and defined in `defaults/main.yml`.

| Variable | Default | Required | Description |
| :--- | :--- | :---: | :--- |
| `longhorn_enabled` | `true` | No | Master switch to run install/configure/verify/uninstall tasks. |
| `longhorn_state` | `"present"` | No | Desired state: `present` (install/configure/verify) or `absent` (uninstall). |
| `longhorn_uninstall_delete_crds` | `true` | No | On uninstall, delete Longhorn CRDs (also clears CRs stuck with finalizers). |
| `longhorn_uninstall_delete_namespace` | `true` | No | On uninstall, delete the Longhorn namespace. |
| `longhorn_uninstall_disable_hook` | `true` | No | Skip the chart's pre-delete hook Job during Helm uninstall. |
| `longhorn_release_name` | `"longhorn"` | No | Helm release name. |
| `longhorn_namespace` | `"longhorn-system"` | No | Namespace for Longhorn components and CRs. |
| `longhorn_chart_repo_name` | `"longhorn"` | No | Helm repository alias. |
| `longhorn_chart_repo_url` | `"https://charts.longhorn.io"` | No | Helm repository URL. |
| `longhorn_chart_ref` | `"longhorn/longhorn"` | No | Chart reference. |
| `longhorn_chart_version` | `"1.8.1"` | **Yes** | Pinned chart version (must not be empty). |
| `longhorn_values` | `{}` | No | Inline Helm values merged into the release. |
| `longhorn_kubeconfig` | `$KUBECONFIG` | No | Path to kubeconfig file. |
| `longhorn_kube_context` | `""` | No | Kubeconfig context to target. |
| `longhorn_atomic` | `true` | No | Enable Helm atomic install/upgrade with rollback. |
| `longhorn_wait` | `true` | No | Wait for chart resources to become ready. |
| `longhorn_wait_timeout` | `"15m0s"` | No | Helm wait timeout. |
| `longhorn_controller_wait_retries` | `60` | No | Retries when waiting for manager/webhook readiness. |
| `longhorn_controller_wait_delay` | `10` | No | Delay (seconds) between readiness retries. |
| `longhorn_storage_class_name` | `"longhorn"` | No | Name of the StorageClass created by the chart. |
| `longhorn_default_class` | `true` | No | Expected default-class state of the Longhorn StorageClass. |
| `longhorn_recurring_jobs` | `[]` | No | Optional list of `RecurringJob` definitions. |

### `longhorn_recurring_jobs` item schema

```yaml
longhorn_recurring_jobs:
  - name: "daily-backup"       # Required, unique, valid K8s resource name
    cron: "0 2 * * *"          # Required, 5-field cron schedule
    task: "backup"             # Required: backup | snapshot | snapshot-force | backup-force
    concurrency: 2             # Optional, default 2
    retain: 3                  # Optional, default 1
    labels: {}                 # Optional labels attached to created snapshots/backups
    groups: []                 # Optional RecurringJob groups
    parameters: {}             # Optional task parameters (e.g. full-backup-interval)
```

### Tags

- `longhorn` – all role tasks
- `preflight` – input validation (also runs with `always`)
- `install` – Helm chart install/upgrade
- `configure` – readiness waits and `RecurringJob` management (`recurring_jobs` for jobs only)
- `verify` – post-install assertions
- `uninstall` – remove Helm release, CRDs and namespace

---

## Dependencies

- `roles/base/helm` (`helm_base`) – invoked through `ansible.builtin.include_role` in `tasks/install.yml`.

---

## Example Playbook

```yaml
---
- name: Deploy Longhorn storage for Kubernetes
  hosts: localhost
  connection: local
  gather_facts: false

  vars:
    longhorn_values:
      defaultSettings:
        defaultReplicaCount: 3
        defaultDataPath: "/var/lib/longhorn"
      persistence:
        defaultClass: true
        defaultClassReplicaCount: 3

    longhorn_recurring_jobs:
      - name: "daily-backup"
        cron: "0 2 * * *"
        task: "backup"
        concurrency: 2
        retain: 3

  roles:
    - role: k8s/longhorn  # noqa: role-name[path]
```

```bash
ansible-playbook -i inventories/staging/hosts playbooks/k8s/longhorn.yml -Dv -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy" --vault-password-file .vault_pass
```

Uninstall (either form):

```bash
ansible-playbook -i inventories/staging/hosts playbooks/k8s/longhorn.yml --tags uninstall
# or
ansible-playbook -i inventories/staging/hosts playbooks/k8s/longhorn.yml -e "longhorn_state=absent"
```

---

## What the role does

1. **Preflight** – validates chart version, namespace, release name, StorageClass name and `longhorn_recurring_jobs` entries.
2. **Install** – calls `helm_base` to add the Longhorn repository and install/upgrade the pinned chart.
3. **Configure** – waits for the `longhorn-manager` DaemonSet, `longhorn-driver-deployer` Deployment and admission webhook endpoints, then applies one `RecurringJob` per configured item and removes obsolete Ansible-managed jobs.
4. **Verify** – asserts configured `RecurringJob` resources exist, the Longhorn StorageClass exists and its default-class annotation matches `longhorn_default_class`.
5. **Uninstall** (`longhorn_state=absent` or `--tags uninstall`) – uninstalls the Helm release via `helm_base`, deletes Longhorn CRDs and the namespace. Persistent volumes and node data under `/var/lib/longhorn` are intentionally left untouched.

---

## Verification

```bash
kubectl -n longhorn-system get pods
kubectl -n longhorn-system get daemonset longhorn-manager
kubectl -n longhorn-system get recurringjobs.longhorn.io
kubectl get storageclass longhorn
```

---

## License

MIT
