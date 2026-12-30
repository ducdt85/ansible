# Ansible Role: `kube_prometheus_stack`

## Overview

`kube_prometheus_stack` installs and configures the
[prometheus-community/kube-prometheus-stack](https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack)
Helm chart (Prometheus Operator, Prometheus, Alertmanager and Grafana) on
Kubernetes.

It configures 15-day Prometheus retention with a 50Gi PVC, scrapes the external
MinIO cluster metrics endpoint, provisions a 10Gi Grafana PVC and pre-configures
correlated `Loki` and `Tempo` Grafana datasources with bidirectional
trace/log links.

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
- Loki gateway reachable at `loki-gateway` and Tempo gateway reachable at
  `tempo-distributed-gateway` (deployed by `k8s/loki` and `k8s/tempo`).
- External MinIO cluster metrics endpoint reachable via the HAProxy VIP.
- A default StorageClass (or explicit storage class variables) for the 50Gi
  Prometheus and 10Gi Grafana PVCs.

---

## Role Variables

All variables are prefixed with `kube_prometheus_stack_` and defined in
`defaults/main.yml`.

| Variable | Default | Required | Description |
| :--- | :--- | :---: | :--- |
| `kube_prometheus_stack_enabled` | `true` | No | Master switch for install/configure/verify/uninstall. |
| `kube_prometheus_stack_state` | `"present"` | No | Desired state: `present` or `absent`. |
| `kube_prometheus_stack_uninstall_delete_crds` | `false` | No | On uninstall, delete `*.monitoring.coreos.com` CRDs (shared). |
| `kube_prometheus_stack_uninstall_delete_namespace` | `false` | No | On uninstall, delete the shared namespace. |
| `kube_prometheus_stack_uninstall_disable_hook` | `true` | No | Skip chart pre-delete hook Jobs. |
| `kube_prometheus_stack_release_name` | `"kube-prometheus-stack"` | No | Helm release name. |
| `kube_prometheus_stack_namespace` | `observability_namespace` | No | Target namespace. |
| `kube_prometheus_stack_chart_repo_name` | `"prometheus-community"` | No | Helm repository alias. |
| `kube_prometheus_stack_chart_repo_url` | `"https://prometheus-community.github.io/helm-charts"` | No | Helm repository URL. |
| `kube_prometheus_stack_chart_ref` | `"prometheus-community/kube-prometheus-stack"` | No | Chart reference. |
| `kube_prometheus_stack_chart_version` | `observability_chart_versions.kube_prometheus_stack` (`88.3.0`) | **Yes** | Pinned chart version. |
| `kube_prometheus_stack_values` | `{}` | No | Inline Helm values overriding the rendered template. |
| `kube_prometheus_stack_kubeconfig` | `$KUBECONFIG` | No | Path to kubeconfig file. |
| `kube_prometheus_stack_kube_context` | `""` | No | Kubeconfig context to target. |
| `kube_prometheus_stack_atomic` | `true` | No | Enable Helm atomic install/upgrade with rollback. |
| `kube_prometheus_stack_wait` | `true` | No | Wait for chart resources to become ready. |
| `kube_prometheus_stack_wait_timeout` | `"20m0s"` | No | Helm wait timeout. |
| `kube_prometheus_stack_wait_retries` | `60` | No | Retries waiting for Prometheus/Grafana readiness. |
| `kube_prometheus_stack_wait_delay` | `10` | No | Delay (seconds) between readiness retries. |
| `kube_prometheus_stack_prometheus_retention` | `"15d"` | No | Prometheus metric retention. |
| `kube_prometheus_stack_prometheus_storage_size` | `"50Gi"` | No | Prometheus PVC size. |
| `kube_prometheus_stack_prometheus_storage_class` | `""` | No | Optional StorageClass for Prometheus. |
| `kube_prometheus_stack_minio_metrics_path` | `"/minio/v2/metrics/cluster"` | No | MinIO cluster metrics path. |
| `kube_prometheus_stack_minio_scrape_target` | derived from `observability_minio_endpoint` | **Yes** | `host:port` of the external MinIO VIP. |
| `kube_prometheus_stack_minio_scrape_scheme` | derived from endpoint (`http`/`https`) | No | Scrape scheme. |
| `kube_prometheus_stack_grafana_storage_size` | `"10Gi"` | No | Grafana PVC size. |
| `kube_prometheus_stack_grafana_storage_class` | `""` | No | Optional StorageClass for Grafana. |
| `kube_prometheus_stack_grafana_admin_user` | `"admin"` | No | Grafana admin user. |
| `kube_prometheus_stack_grafana_admin_password` | `observability_grafana_admin_password` | No | Grafana admin password (vault). |
| `kube_prometheus_stack_loki_datasource_url` | `observability_loki_gateway_url` | No | Loki gateway URL for Grafana datasource. |
| `kube_prometheus_stack_tempo_datasource_url` | `observability_tempo_gateway_url` | No | Tempo gateway URL for Grafana datasource. |
| `kube_prometheus_stack_prometheus_cr_name` | `<release>-prometheus` | No | Expected Prometheus CR name. |
| `kube_prometheus_stack_prometheus_statefulset_name` | `prometheus-<release>-prometheus` | No | Expected Prometheus StatefulSet name. |
| `kube_prometheus_stack_grafana_deployment_name` | `<release>-grafana` | No | Expected Grafana Deployment name. |
| `kube_prometheus_stack_prometheus_resources` | from `observability_resources.prometheus.prometheus` | No | Resource requests/limits. |
| `kube_prometheus_stack_grafana_resources` | from `observability_resources.prometheus.grafana` | No | Resource requests/limits. |
| `kube_prometheus_stack_alertmanager_resources` | from `observability_resources.prometheus.alertmanager` | No | Resource requests/limits. |
| `kube_prometheus_stack_prometheus_operator_resources` | from `observability_resources.prometheus.prometheus_operator` | No | Resource requests/limits. |

### Tags

- `kube_prometheus_stack` – all role tasks
- `preflight` – input validation (also runs with `always`)
- `install` – stale-release check and Helm install/upgrade
- `configure` – readiness waits for Prometheus and Grafana
- `verify` – post-install assertions
- `uninstall` – remove Helm release, release secrets, optional CRDs/namespace

---

## Dependencies

- `roles/base/helm` (`helm_base`) – invoked through `ansible.builtin.include_role`
  in `tasks/install.yml` and `tasks/uninstall.yml`.
- `k8s/observability_common` – provides the namespace and shared configuration.

---

## Example Playbook

```yaml
---
- name: Deploy kube-prometheus-stack
  hosts: k8s_control_plane[0]
  gather_facts: false

  roles:
    - role: k8s/kube_prometheus_stack  # noqa: role-name[path]
```

```bash
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags prometheus --vault-password-file .vault_pass
# or
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags grafana --vault-password-file .vault_pass
```

Uninstall (either form):

```bash
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml --tags uninstall
# or
ansible-playbook -i inventories/prod/hosts playbooks/observability.yml -e "kube_prometheus_stack_state=absent"
```

---

## What the role does

1. **Preflight** – validates chart version, retention/storage sizes, MinIO
   scrape target/path and Loki/Tempo datasource URLs.
2. **Install** – detects stale Helm releases, then calls `base/helm` to install
   or upgrade the pinned `kube-prometheus-stack` chart with the rendered
   `templates/values.yml.j2` values:
   - Prometheus: 15-day retention, 50Gi PVC, remote-write receiver enabled,
     `additionalScrapeConfigs` for the external MinIO cluster metrics
     (`/minio/v2/metrics/cluster`);
   - Grafana: 10Gi PVC and pre-configured `Loki` and `Tempo` datasources with
     bidirectional correlation (`derivedFields` regex for `trace_id` on Loki;
     `tracesToLogsV2`, `serviceMap` and `nodeGraph` on Tempo);
   - resource requests/limits from `observability_resources`.
3. **Configure** – waits for the Prometheus StatefulSet and Grafana Deployment.
4. **Verify** – asserts the Prometheus CR and Grafana Deployment exist.
5. **Uninstall** – uninstalls the Helm release, purges leftover release secrets
   and optionally deletes Prometheus Operator CRDs and the namespace. PVCs are
   left untouched.

---

## Verification

```bash
kubectl -n monitoring get prometheus kube-prometheus-stack-prometheus
kubectl -n monitoring get statefulset prometheus-kube-prometheus-stack-prometheus
kubectl -n monitoring get deployment kube-prometheus-stack-grafana
kubectl -n monitoring get secret kube-prometheus-stack-grafana
```

---

## License

MIT
