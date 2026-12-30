# Ansible Role: `grafana_alloy`

## Overview

`grafana_alloy` deploys [Grafana Alloy](https://grafana.com/docs/alloy/latest/)
as a DaemonSet using the official `grafana/alloy` Helm chart. It is the single
collector for the cluster, handling both pod log collection (replacing Fluent
Bit and Promtail) and OTLP trace ingestion.

Alloy runs on every node (tolerating all taints), mounts the host `/var/log`,
discovers local-node pods via `discovery.kubernetes`, reads
`/var/log/pods/*$1/*.log` with `loki.source.file`, drops successful
`/healthz|/readyz|/metrics` 200 OK logs and batches logs (`1MiB` / `1s`) to
`loki-gateway`. For tracing, it exposes `otelcol.receiver.otlp` (gRPC 4317, HTTP
4318), batches (`1024` spans / `2s`) with `otelcol.processor.batch` and exports
via `otelcol.exporter.otlp` to `tempo-distributed-distributor:4317`.

The role delegates all Helm lifecycle operations to the reusable `base/helm`
role.

---

## Requirements

### Control Node
- **Ansible:** `>= 2.15`
- **Helm CLI:** `>= 3.12`
- **Python Libraries:** `kubernetes >= 24.2.0`, `PyYAML >= 6.0`
- **Ansible Collections:** `kubernetes.core >= 2.4.0`

### Target Cluster
- Shared `monitoring` namespace created by `k8s/observability_common`.
- Loki gateway reachable at `loki-gateway` and Tempo distributor reachable at
  `tempo-distributed-distributor:4317` (deployed by `k8s/loki` and `k8s/tempo`).
- Worker nodes exposing container logs under `/var/log/pods`.

---

## Role Variables

All variables are prefixed with `grafana_alloy_` and defined in
`defaults/main.yml`.

| Variable | Default | Required | Description |
| :--- | :--- | :---: | :--- |
| `grafana_alloy_enabled` | `true` | No | Master switch for install/configure/verify/uninstall. |
| `grafana_alloy_state` | `"present"` | No | Desired state: `present` or `absent`. |
| `grafana_alloy_uninstall_delete_crds` | `false` | No | No CRDs are created (`crds.create: false`). |
| `grafana_alloy_uninstall_delete_namespace` | `false` | No | On uninstall, delete the shared namespace. |
| `grafana_alloy_uninstall_disable_hook` | `true` | No | Skip chart pre-delete hook Jobs. |
| `grafana_alloy_release_name` | `"alloy"` | No | Helm release name (DaemonSet/Service name). |
| `grafana_alloy_namespace` | `observability_namespace` | No | Target namespace. |
| `grafana_alloy_chart_repo_name` | `"grafana"` | No | Helm repository alias. |
| `grafana_alloy_chart_repo_url` | `"https://grafana.github.io/helm-charts"` | No | Helm repository URL. |
| `grafana_alloy_chart_ref` | `"grafana/alloy"` | No | Chart reference. |
| `grafana_alloy_chart_version` | `observability_chart_versions.grafana_alloy` (`1.11.1`) | **Yes** | Pinned chart version. |
| `grafana_alloy_values` | `{}` | No | Inline Helm values overriding the rendered template. |
| `grafana_alloy_kubeconfig` | `$KUBECONFIG` | No | Path to kubeconfig file. |
| `grafana_alloy_kube_context` | `""` | No | Kubeconfig context to target. |
| `grafana_alloy_atomic` | `true` | No | Enable Helm atomic install/upgrade with rollback. |
| `grafana_alloy_wait` | `true` | No | Wait for chart resources to become ready. |
| `grafana_alloy_wait_timeout` | `"10m0s"` | No | Helm wait timeout. |
| `grafana_alloy_wait_retries` | `60` | No | Retries waiting for the DaemonSet. |
| `grafana_alloy_wait_delay` | `10` | No | Delay (seconds) between readiness retries. |
| `grafana_alloy_loki_push_url` | `<loki-gateway-url>/loki/api/v1/push` | **Yes** | Loki push endpoint. |
| `grafana_alloy_log_batch_size` | `"1MiB"` | No | Loki write batch size. |
| `grafana_alloy_log_batch_wait` | `"1s"` | No | Loki write batch wait. |
| `grafana_alloy_tempo_otlp_endpoint` | `tempo-distributed-distributor...:4317` | **Yes** | Tempo OTLP gRPC endpoint. |
| `grafana_alloy_otlp_grpc_port` | `4317` | No | OTLP gRPC receiver port. |
| `grafana_alloy_otlp_http_port` | `4318` | No | OTLP HTTP receiver port. |
| `grafana_alloy_trace_batch_size` | `1024` | No | OTel batch processor max batch size. |
| `grafana_alloy_trace_batch_timeout` | `"2s"` | No | OTel batch processor timeout. |
| `grafana_alloy_resources` | from `observability_resources.alloy` | No | Resource requests/limits. |

### Tags

- `grafana_alloy` – all role tasks
- `preflight` – input validation (also runs with `always`)
- `install` – stale-release check and Helm install/upgrade
- `configure` – readiness wait for the DaemonSet
- `verify` – post-install assertions
- `uninstall` – remove Helm release, release secrets and optionally namespace

---

## Dependencies

- `roles/base/helm` (`helm_base`) – invoked through `ansible.builtin.include_role`
  in `tasks/install.yml` and `tasks/uninstall.yml`.
- `k8s/observability_common` – provides the namespace and shared configuration.

---

## Example Playbook

```yaml
---
- name: Deploy Grafana Alloy
  hosts: k8s_control_plane[0]
  gather_facts: false

  roles:
    - role: k8s/grafana_alloy  # noqa: role-name[path]
```

```bash
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags alloy --vault-password-file .vault_pass
```

Uninstall (either form):

```bash
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags uninstall
# or
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml -e "grafana_alloy_state=absent"
```

---

## What the role does

1. **Preflight** – validates chart version, Loki push URL, Tempo OTLP endpoint
   and batch/OTLP settings.
2. **Install** – detects stale Helm releases, then calls `base/helm` to install
   or upgrade the pinned `grafana/alloy` chart with the rendered
   `templates/values.yml.j2` values:
   - DaemonSet tolerating all taints and mounting host `/var/log`;
   - chart-injected `HOSTNAME` (from `spec.nodeName`) used by
     `discovery.relabel` to keep only pods on the local node;
   - `discovery.kubernetes` pod discovery and `loki.source.file` reading
     `/var/log/pods/*$1/*.log`;
   - `loki.process` `stage.drop` for 200 OK `/healthz|/readyz|/metrics`;
   - `loki.write` batching `1MiB` / `1s` to `loki-gateway`;
   - `otelcol.receiver.otlp` (4317/4318) → `otelcol.processor.batch`
     (1024 / 2s) → `otelcol.exporter.otlp` to
     `tempo-distributed-distributor:4317`.
3. **Configure** – waits for the DaemonSet to become fully ready.
4. **Verify** – asserts the DaemonSet exists and every scheduled pod is ready.
5. **Uninstall** – uninstalls the Helm release, purges leftover release secrets
   and optionally deletes the namespace.

---

## Verification

```bash
kubectl -n monitoring get daemonset alloy
kubectl -n monitoring get pods -l app.kubernetes.io/instance=alloy
kubectl -n monitoring get configmap alloy -o yaml
kubectl -n monitoring get svc alloy
```

---

## License

MIT
