# Ansible Role: `tempo`

## Overview

`tempo` installs and configures [Grafana Tempo](https://grafana.com/oss/tempo/)
in distributed mode using the official `grafana/tempo-distributed` Helm chart,
backed by an external MinIO S3-compatible bucket (`tempo-traces`). It deploys 2
`ingester` (15Gi PVC), 2 `distributor`, 2 `querier`, 1 `compactor` and 2
`gateway` replicas, enables OTLP ingestion, 14-day retention and the
metrics-generator processors `service-graphs` and `span-metrics`.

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
- Pre-existing external MinIO bucket `tempo-traces`.
- A default StorageClass (or `tempo_storage_class`) for the ingester PVCs.
- Prometheus with `--web.enable-remote-write-receiver` for metrics-generator
  remote write (provided by `k8s/kube_prometheus_stack`).

---

## Role Variables

All variables are prefixed with `tempo_` and defined in `defaults/main.yml`.

| Variable | Default | Required | Description |
| :--- | :--- | :---: | :--- |
| `tempo_enabled` | `true` | No | Master switch for install/configure/verify/uninstall. |
| `tempo_state` | `"present"` | No | Desired state: `present` or `absent`. |
| `tempo_uninstall_delete_crds` | `false` | No | Chart ships no CRDs; kept for interface parity. |
| `tempo_uninstall_delete_namespace` | `false` | No | On uninstall, delete the shared namespace. |
| `tempo_uninstall_disable_hook` | `true` | No | Skip chart pre-delete hook Jobs. |
| `tempo_release_name` | `"tempo-distributed"` | No | Helm release name (`tempo-distributed-*` services). |
| `tempo_namespace` | `observability_namespace` | No | Target namespace. |
| `tempo_chart_repo_name` | `"grafana"` | No | Helm repository alias. |
| `tempo_chart_repo_url` | `"https://grafana.github.io/helm-charts"` | No | Helm repository URL. |
| `tempo_chart_ref` | `"grafana/tempo-distributed"` | No | Chart reference. |
| `tempo_chart_version` | `observability_chart_versions.tempo` (`1.61.3`) | **Yes** | Pinned chart version. |
| `tempo_values` | `{}` | No | Inline Helm values overriding the rendered template. |
| `tempo_kubeconfig` | `$KUBECONFIG` | No | Path to kubeconfig file. |
| `tempo_kube_context` | `""` | No | Kubeconfig context to target. |
| `tempo_atomic` | `true` | No | Enable Helm atomic install/upgrade with rollback. |
| `tempo_wait` | `true` | No | Wait for chart resources to become ready. |
| `tempo_wait_timeout` | `"20m0s"` | No | Helm wait timeout. |
| `tempo_wait_retries` | `60` | No | Retries waiting for Tempo workloads. |
| `tempo_wait_delay` | `10` | No | Delay (seconds) between readiness retries. |
| `tempo_minio_endpoint` | `observability_minio_endpoint` | **Yes** | External MinIO S3 endpoint URL. |
| `tempo_minio_region` | `"us-east-1"` | No | S3 region for the MinIO client. |
| `tempo_minio_insecure` | `true` | No | Allow plain HTTP to the MinIO endpoint. |
| `tempo_minio_secret_name` | `"observability-minio-secret"` | **Yes** | Secret holding `access_key_id` / `secret_access_key`. |
| `tempo_traces_bucket` | `"tempo-traces"` | **Yes** | Pre-existing trace bucket. |
| `tempo_ingester_replicas` | `2` | No | Ingester replicas. |
| `tempo_distributor_replicas` | `2` | No | Distributor replicas. |
| `tempo_querier_replicas` | `2` | No | Querier replicas. |
| `tempo_compactor_replicas` | `1` | No | Compactor replicas. |
| `tempo_gateway_replicas` | `2` | No | Gateway replicas. |
| `tempo_metrics_generator_replicas` | `1` | No | Metrics-generator replicas. |
| `tempo_ingester_size` | `"15Gi"` | No | PVC size per ingester replica. |
| `tempo_replication_factor` | `2` | No | Ingester replication factor (≤ ingester replicas). |
| `tempo_storage_class` | `""` | No | Optional StorageClass for ingester PVCs. |
| `tempo_retention` | `"336h"` | No | Trace retention (14 days) enforced by compactor. |
| `tempo_metrics_generator_processors` | `["service-graphs", "span-metrics"]` | No | Enabled metrics-generator processors. |
| `tempo_metrics_generator_remote_write_url` | `observability_prometheus_remote_write_url` | No | Prometheus remote-write endpoint. |
| `tempo_ingester_resources` | from `observability_resources.tempo.ingester` | No | Resource requests/limits. |
| `tempo_distributor_resources` | from `observability_resources.tempo.distributor` | No | Resource requests/limits. |
| `tempo_querier_resources` | from `observability_resources.tempo.querier` | No | Resource requests/limits. |
| `tempo_compactor_resources` | from `observability_resources.tempo.compactor` | No | Resource requests/limits. |
| `tempo_gateway_resources` | from `observability_resources.tempo.gateway` | No | Resource requests/limits. |
| `tempo_metrics_generator_resources` | from `observability_resources.tempo.metrics_generator` | No | Resource requests/limits. |

### Tags

- `tempo` – all role tasks
- `preflight` – input validation (also runs with `always`)
- `install` – stale-release check and Helm install/upgrade
- `configure` – readiness waits for ingester/distributor/querier/compactor/gateway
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
- name: Deploy Tempo
  hosts: k8s_control_plane[0]
  gather_facts: false

  roles:
    - role: k8s/tempo  # noqa: role-name[path]
```

```bash
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags tempo --vault-password-file .vault_pass
```

Uninstall (either form):

```bash
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags uninstall
# or
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml -e "tempo_state=absent"
```

---

## What the role does

1. **Preflight** – validates chart version, MinIO endpoint/bucket/secret,
   replica counts, replication factor, retention and processor names.
2. **Install** – detects stale Helm releases, then calls `base/helm` to install
   or upgrade the pinned `grafana/tempo-distributed` chart with the rendered
   `templates/values.yml.j2` values:
   - 2 ingesters (15Gi PVC), 2 distributors, 2 queriers, 1 compactor, 2 gateways;
   - S3 backend pointing to the external MinIO `tempo-traces` bucket;
   - 14-day (`336h`) retention via compactor;
   - metrics-generator enabled with `service-graphs` and `span-metrics`;
   - OTLP gRPC/HTTP receivers enabled on the distributor;
   - MinIO credentials injected from `observability-minio-secret` via
     `extraEnv` and `-config.expand-env=true`.
3. **Configure** – waits for all Tempo workloads to be ready.
4. **Verify** – asserts the Tempo StatefulSet and Deployments exist.
5. **Uninstall** – uninstalls the Helm release, purges leftover release secrets
   and optionally deletes the namespace. PVCs and MinIO data are left untouched.

---

## Verification

```bash
kubectl -n monitoring get pods -l app.kubernetes.io/instance=tempo-distributed
kubectl -n monitoring get statefulset tempo-distributed-ingester
kubectl -n monitoring get deployment tempo-distributed-distributor tempo-distributed-querier
kubectl -n monitoring get deployment tempo-distributed-compactor tempo-distributed-gateway
```

---

## License

MIT
