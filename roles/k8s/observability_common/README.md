# Ansible Role: `observability_common`

## Overview

`observability_common` prepares the shared Kubernetes prerequisites required by
the observability stack (Loki, Tempo, kube-prometheus-stack and Grafana Alloy).
It validates the shared MinIO endpoint/credentials, ensures the `monitoring`
namespace exists, creates the `observability-minio-secret` Secret used by Loki
and Tempo, and optionally creates an internal CA ConfigMap.

Every task is idempotent and safe to re-run. Secrets are handled with
`no_log: true` so credentials never appear in Ansible output.

---

## Requirements

### Control Node
- **Ansible:** `>= 2.15`
- **Python Libraries:** `kubernetes >= 24.2.0`, `PyYAML >= 6.0`
- **Ansible Collections:** `kubernetes.core >= 2.4.0`

```bash
ansible-galaxy collection install -r requirements.yml
```

### Target Cluster
- A running Kubernetes cluster reachable via `kubeconfig`.
- RBAC permissions to manage namespaces, Secrets and ConfigMaps in the
  `monitoring` namespace.

### Required shared variables
Defined in `inventories/<env>/group_vars/k8s_cluster/observability.yml`
and the vault-encrypted `vault.yml`:

- `observability_namespace`
- `observability_minio_endpoint`
- `observability_minio_access_key` (vault)
- `observability_minio_secret_key` (vault)
- `observability_minio_secret_name`
- `observability_minio_ca_cert` / `observability_minio_ca_configmap_name`
  (optional)

---

## Role Variables

All role-scoped variables are prefixed with `observability_common_`.

| Variable | Default | Required | Description |
| :--- | :--- | :---: | :--- |
| `observability_common_enabled` | `true` | No | Master switch for the role. |
| `observability_common_state` | `"present"` | No | Desired state: `present` or `absent`. |
| `observability_common_uninstall_delete_namespace` | `false` | No | On uninstall, also delete the shared `monitoring` namespace. |
| `observability_common_kubeconfig` | `$KUBECONFIG` | No | Path to kubeconfig file. |
| `observability_common_kube_context` | `""` | No | Kubeconfig context to target. |

### Tags

- `observability_common` – all role tasks
- `preflight` – input validation (also runs with `always`)
- `configure` – namespace, Secret and ConfigMap creation
- `verify` – post-create assertions
- `uninstall` – remove the Secret, ConfigMap and optionally the namespace

---

## Dependencies

None.

---

## Example Playbook

```yaml
---
- name: Prepare observability prerequisites
  hosts: k8s_control_plane[0]
  gather_facts: false

  roles:
    - role: k8s/observability_common  # noqa: role-name[path]
```

```bash
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags common --vault-password-file .vault_pass
```

Uninstall (either form):

```bash
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags uninstall
# or
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml -e "observability_common_state=absent"
```

---

## What the role does

1. **Preflight** – asserts `observability_minio_endpoint` is an HTTP(S) URL and
   that the vault-backed MinIO credentials and object names are non-empty.
2. **Configure** – applies the `monitoring` namespace, the
   `observability-minio-secret` Secret (`access_key_id`, `secret_access_key`)
   and, when `observability_minio_ca_cert` is set, the
   `observability-minio-ca` ConfigMap.
3. **Verify** – asserts the namespace, Secret and optional ConfigMap exist.
4. **Uninstall** – removes the Secret and optional ConfigMap. The shared
   namespace is deleted only when `observability_common_uninstall_delete_namespace`
   is `true`.

---

## Verification

```bash
kubectl get namespace monitoring
kubectl -n monitoring get secret observability-minio-secret
kubectl -n monitoring get configmap observability-minio-ca
```

---

## License

MIT
