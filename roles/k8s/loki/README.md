# Ansible Role: `loki`

## Overview

`loki` installs and configures [Grafana Loki](https://grafana.com/oss/loki/) in
`SimpleScalable` mode using the official `grafana/loki` Helm chart, backed by an
external MinIO S3-compatible cluster. It deploys 2 `write`, 2 `read`, 2
`backend` and 2 `gateway` replicas with TSDB v13 schema, 30-day retention via
the compactor, tuned ingestion limits for 15GB/day and Memcached caches.

The role delegates all Helm lifecycle operations to the reusable `base/helm`
role and injects MinIO credentials from the shared `observability-minio-secret`
Secret using `extraEnv` plus `-config.expand-env=true`.

---

## Requirements

### Control Node
- **Ansible:** `>= 2.15`
- **Helm CLI:** `>= 3.12`
- **Python Libraries:** `kubernetes >= 24.2.0`, `PyYAML >= 6.0`
- **Ansible Collections:** `kubernetes.core >= 2.4.0`

### Target Cluster
- Shared `monitoring` namespace and `observability-minio-secret` Secret created
  by `k8s/observability_common`.
- External MinIO buckets `loki-chunks`, `loki-ruler` and `loki-admin` must
  already exist.
- A default StorageClass (or `loki_storage_class`) for the 30Gi WAL and 15Gi
  backend PVCs.

---

## Role Variables

All variables are prefixed with `loki_` and defined in `defaults/main.yml`.

| Variable | Default | Required | Description |
| :--- | :--- | :---: | :--- |
| `loki_enabled` | `true` | No | Master switch for install/configure/verify/uninstall. |
| `loki_state` | `"present"` | No | Desired state: `present` or `absent`. |
| `loki_uninstall_delete_crds` | `false` | No | Chart ships no CRDs; kept for interface parity. |
| `loki_uninstall_delete_namespace` | `false` | No | On uninstall, delete the shared namespace. |
| `loki_uninstall_disable_hook` | `true` | No | Skip chart pre-delete hook Jobs. |
| `loki_release_name` | `"loki"` | No | Helm release name (`loki-gateway` service prefix). |
| `loki_namespace` | `observability_namespace` | No | Target namespace. |
| `loki_chart_repo_name` | `"grafana"` | No | Helm repository alias. |
| `loki_chart_repo_url` | `"https://grafana.github.io/helm-charts"` | No | Helm repository URL. |
| `loki_chart_ref` | `"grafana/loki"` | No | Chart reference. |
| `loki_chart_version` | `observability_chart_versions.loki` (`7.3.0`) | **Yes** | Pinned chart version. |
| `loki_values` | `{}` | No | Inline Helm values overriding the rendered template. |
| `loki_kubeconfig` | `$KUBECONFIG` | No | Path to kubeconfig file. |
| `loki_kube_context` | `""` | No | Kubeconfig context to target. |
| `loki_atomic` | `true` | No | Enable Helm atomic install/upgrade with rollback. |
| `loki_wait` | `true` | No | Wait for chart resources to become ready. |
| `loki_wait_timeout` | `"20m0s"` | No | Helm wait timeout. |
| `loki_wait_retries` | `60` | No | Retries waiting for SimpleScalable workloads. |
| `loki_wait_delay` | `10` | No | Delay (seconds) between readiness retries. |
| `loki_minio_endpoint` | `observability_minio_endpoint` | **Yes** | External MinIO S3 endpoint URL. |
| `loki_minio_region` | `"us-east-1"` | No | S3 region for the MinIO client. |
| `loki_minio_insecure` | `true` | No | Allow plain HTTP to the MinIO endpoint. |
| `loki_minio_secret_name` | `"observability-minio-secret"` | **Yes** | Secret holding `access_key_id` / `secret_access_key`. |
| `loki_chunks_bucket` | `"loki-chunks"` | **Yes** | Pre-existing chunk bucket. |
| `loki_ruler_bucket` | `"loki-ruler"` | **Yes** | Pre-existing ruler bucket. |
| `loki_admin_bucket` | `"loki-admin"` | **Yes** | Pre-existing admin API bucket. |
| `loki_write_replicas` | `2` | No | Write path replicas. |
| `loki_read_replicas` | `2` | No | Read path replicas. |
| `loki_backend_replicas` | `2` | No | Backend replicas. |
| `loki_gateway_replicas` | `2` | No | Nginx gateway replicas. |
| `loki_write_wal_size` | `"30Gi"` | No | WAL PVC size per write replica. |
| `loki_backend_size` | `"15Gi"` | No | PVC size per backend replica. |
| `loki_replication_factor` | `2` | No | WAL replication factor (≤ write replicas). |
| `loki_storage_class` | `""` | No | Optional StorageClass for Loki PVCs. |
| `loki_retention_period` | `"720h"` | No | Log retention (30 days). |
| `loki_ingestion_rate_mb` | `25` | No | Per-tenant ingestion rate limit (MB/s). |
| `loki_ingestion_burst_size_mb` | `50` | No | Per-tenant ingestion burst size (MB). |
| `loki_chunks_cache_memory` | `1024` | No | Memcached chunks cache memory (MiB). |
| `loki_results_cache_memory` | `512` | No | Memcached results cache memory (MiB). |
| `loki_write_resources` | from `observability_resources.loki.write` | No | Resource requests/limits. |
| `loki_read_resources` | from `observability_resources.loki.read` | No | Resource requests/limits. |
| `loki_backend_resources` | from `observability_resources.loki.backend` | No | Resource requests/limits. |
| `loki_gateway_resources` | from `observability_resources.loki.gateway` | No | Resource requests/limits. |

### Tags

- `loki` – all role tasks
- `preflight` – input validation (also runs with `always`)
- `install` – stale-release check and Helm install/upgrade
- `configure` – readiness waits for write/read/backend/gateway
- `verify` – post-install assertions
- `uninstall` – remove Helm release, release secrets and optionally namespace

---

## Dependencies

- `roles/base/helm` (`helm_base`) – invoked through `ansible.builtin.include_role`
  in `tasks/install.yml` and `tasks/uninstall.yml`.
- `k8s/observability_common` – provides the namespace and MinIO Secret.

---

## Example Playbook

```yaml
---
- name: Deploy Loki
  hosts: k8s_control_plane[0]
  gather_facts: false

  roles:
    - role: k8s/loki  # noqa: role-name[path]
```

```bash
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags loki --vault-password-file .vault_pass
```

Uninstall (either form):

```bash
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags uninstall
# or
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml -e "loki_state=absent"
```

---

## What the role does

1. **Preflight** – validates chart version, MinIO endpoint/buckets/secret,
   replica counts, replication factor, retention and cache settings.
2. **Install** – detects stale Helm releases, then calls `base/helm` to install
   or upgrade the pinned `grafana/loki` chart with the rendered
   `templates/values.yml.j2` values:
   - `SimpleScalable` mode (`singleBinary.replicas: 0`), 2 write/read/backend/gateway replicas;
   - TSDB `v13` schema, S3 storage with `s3ForcePathStyle: true`;
   - 30-day (`720h`) retention with compactor enabled;
   - ingestion rate 25 MB/s, burst 50 MB;
   - Memcached `chunksCache` (1024Mi) and `resultsCache` (512Mi);
   - MinIO credentials injected from `observability-minio-secret` via
     `extraEnv` and `-config.expand-env=true`.
3. **Configure** – waits for the write/read/backend/gateway workloads to be ready.
4. **Verify** – asserts the Loki deployments and StatefulSets exist.
5. **Uninstall** – uninstalls the Helm release, purges leftover release secrets
   and optionally deletes the namespace. PVCs and MinIO data are left untouched.

---

## Verification

```bash
kubectl -n monitoring get pods -l app.kubernetes.io/instance=loki
kubectl -n monitoring get statefulset loki-write loki-backend
kubectl -n monitoring get deployment loki-read loki-gateway
kubectl -n monitoring port-forward svc/loki-gateway 3100:80
curl -s http://127.0.0.1:3100/ready
```

---

## License

MIT
