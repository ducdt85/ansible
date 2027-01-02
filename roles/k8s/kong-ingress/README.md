# Ansible Role: `kong_ingress`

## Overview

`kong_ingress` installs and configures the Kong Ingress Controller (KIC) and Kong Gateway on an existing Kubernetes cluster via the official `kong/kong` Helm chart. It supports:

- **DB-less (default) or database-backed** operating modes (`KONG_DATABASE=off` vs `postgres`), with optional bundled PostgreSQL or external database settings.
- **Kong CRD lifecycle** (`KongPlugin`, `KongClusterPlugin`, `KongConsumer`, `TCPIngress`, `UDPIngress`, `KongIngress`, etc.) installed/upgraded through the chart and awaited for `Established` before dependent resources deploy.
- **Admission webhook readiness** (`kong-validation-webhook`) with explicit `Endpoints` waits and `ValidatingWebhookConfiguration` verification.
- **IngressClass management** with default-class conflict detection before Helm mutates the cluster.
- **Proxy Service exposure**: `LoadBalancer`, `NodePort`, or `ClusterIP`, including MetalLB annotations, static IP/class, source ranges and fixed NodePorts.
- **Admin API security**: loopback-only by default (`admin.enabled=false`); when enabled it is exposed via an internal `ClusterIP` Service only.

The role delegates all Helm repository and chart lifecycle operations to the reusable `base/helm` role. Every task is idempotent and safe to re-run.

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
- A running Kubernetes cluster reachable via `kubeconfig` (`kong_ingress_kubeconfig` or `KUBECONFIG`).
- RBAC permissions to manage namespaces, Helm releases, CRDs, `IngressClass`, `ValidatingWebhookConfiguration` and `Service` resources.
- A LoadBalancer implementation (e.g. MetalLB) if `kong_ingress_proxy_service_type` is `LoadBalancer`.
- Prometheus Operator CRDs (`monitoring.coreos.com/v1`) only when `kong_ingress_service_monitor_enabled` is `true`.

---

## Role Variables

All variables are prefixed with `kong_ingress_` and defined in `defaults/main.yml`.

| Variable | Default | Required | Description |
| :--- | :--- | :---: | :--- |
| `kong_ingress_enabled` | `true` | No | Master switch for install/configure/verify/uninstall tasks. |
| `kong_ingress_state` | `"present"` | No | Desired state: `present` or `absent` (uninstall). |
| `kong_ingress_uninstall_delete_crds` | `true` | No | Delete Kong CRDs (`configuration.konghq.com`) on uninstall. |
| `kong_ingress_uninstall_delete_namespace` | `true` | No | Delete the namespace on uninstall. |
| `kong_ingress_uninstall_disable_hook` | `true` | No | Skip chart pre-delete hooks during Helm uninstall. |
| `kong_ingress_release_name` | `"kong"` | No | Helm release name. |
| `kong_ingress_namespace` | `"kong"` | No | Namespace for Kong components. |
| `kong_ingress_fullname` | `"kong"` | No | Resource name prefix via `fullnameOverride`. |
| `kong_ingress_chart_repo_name` | `"kong"` | No | Helm repository alias. |
| `kong_ingress_chart_repo_url` | `"https://charts.konghq.com"` | No | Official Kong Helm repository URL. |
| `kong_ingress_chart_ref` | `"kong/kong"` | No | Chart reference. |
| `kong_ingress_chart_version` | `"3.4.2"` | **Yes** | Pinned chart version (must not be empty). |
| `kong_ingress_replica_count` | `2` | No | Kong Deployment replicas (proxy + controller containers). |
| `kong_ingress_database_mode` | `"dbless"` | No | `dbless` (`KONG_DATABASE=off`) or `database` (`postgres`). |
| `kong_ingress_database_host` | `""` | Cond. | External PostgreSQL host (required in `database` mode unless bundled). |
| `kong_ingress_database_port` | `5432` | No | External PostgreSQL port. |
| `kong_ingress_database_name` | `"kong"` | No | PostgreSQL database name. |
| `kong_ingress_database_user` | `"kong"` | No | PostgreSQL user name. |
| `kong_ingress_database_password_secret_name` | `""` | Cond. | Existing Secret holding the PostgreSQL password (required in external `database` mode unless `env_from` provides it). |
| `kong_ingress_database_password_secret_key` | `"password"` | No | Key in the password Secret mapped to `KONG_PG_PASSWORD`. |
| `kong_ingress_env_from` | `[]` | No | Extra `envFrom` entries for Kong proxy/init containers. |
| `kong_ingress_postgresql_enabled` | `false` | No | Deploy bundled Bitnami PostgreSQL (requires `database_mode: database`). |
| `kong_ingress_postgresql_image_registry` | `"docker.io"` | No | Registry for the bundled PostgreSQL image. |
| `kong_ingress_postgresql_image_repository` | `""` | Cond. | Repository for the bundled PostgreSQL image (required when enabled). |
| `kong_ingress_postgresql_image_tag` | `""` | Cond. | Tag for the bundled PostgreSQL image (required when enabled). |
| `kong_ingress_install_crds` | `true` | No | Render and upgrade Kong CRDs through the chart. |
| `kong_ingress_crd_names` | see below | No | CRDs awaited as `Established` before dependent resources. |
| `kong_ingress_ingress_class` | `"kong"` | No | IngressClass name used by the controller. |
| `kong_ingress_ingress_class_controller` | `"ingress-controllers.konghq.com/kong"` | No | Expected `IngressClass.spec.controller` value. |
| `kong_ingress_create_ingress_class` | `true` | No | Create the IngressClass with the chart. |
| `kong_ingress_ingress_class_default` | `false` | No | Mark this IngressClass as cluster default. |
| `kong_ingress_ingress_class_annotations` | `{}` | No | Extra IngressClass annotations. |
| `kong_ingress_watch_namespaces` | `[]` | No | Controller watch namespaces (empty watches all). |
| `kong_ingress_admission_webhook_enabled` | `true` | No | Enable the validation webhook. |
| `kong_ingress_admission_webhook_failure_policy` | `"Ignore"` | No | Webhook failure policy: `Ignore` or `Fail`. |
| `kong_ingress_proxy_service_type` | `"LoadBalancer"` | No | Proxy Service type: `LoadBalancer`, `NodePort`, or `ClusterIP`. |
| `kong_ingress_proxy_load_balancer_ip` | `""` | No | Pre-allocated LoadBalancer IP (cloud LB). |
| `kong_ingress_proxy_load_balancer_class` | `""` | No | LoadBalancer class for multi-LB clusters. |
| `kong_ingress_proxy_load_balancer_source_ranges` | `[]` | No | CIDR allow-list for LoadBalancer traffic. |
| `kong_ingress_proxy_external_traffic_policy` | `""` | No | `Local`, `Cluster`, or empty (default). |
| `kong_ingress_proxy_annotations` | `{}` | No | Proxy Service annotations (e.g. MetalLB). |
| `kong_ingress_proxy_http_enabled` | `true` | No | Enable the HTTP listener. |
| `kong_ingress_proxy_http_service_port` | `80` | No | HTTP Service port. |
| `kong_ingress_proxy_http_container_port` | `8000` | No | HTTP container port. |
| `kong_ingress_proxy_http_node_port` | `""` | No | Fixed HTTP NodePort (30000-32767) or auto. |
| `kong_ingress_proxy_tls_enabled` | `true` | No | Enable the HTTPS listener. |
| `kong_ingress_proxy_tls_service_port` | `443` | No | HTTPS Service port. |
| `kong_ingress_proxy_tls_container_port` | `8443` | No | HTTPS container port. |
| `kong_ingress_proxy_tls_node_port` | `""` | No | Fixed HTTPS NodePort (30000-32767) or auto. |
| `kong_ingress_admin_api_enabled` | `false` | No | `false` = loopback only; `true` = internal ClusterIP Service. |
| `kong_ingress_manager_enabled` | `false` | No | Create Kong Manager Service (disabled to avoid NodePort exposure). |
| `kong_ingress_service_monitor_enabled` | `false` | No | Create Prometheus Operator ServiceMonitor. |
| `kong_ingress_service_monitor_labels` | `{}` | No | Extra ServiceMonitor labels for discovery. |
| `kong_ingress_service_monitor_namespace` | `""` | No | ServiceMonitor namespace (empty uses release namespace). |
| `kong_ingress_service_monitor_interval` | `"30s"` | No | ServiceMonitor scrape interval. |
| `kong_ingress_kubeconfig` | `$KUBECONFIG` | No | Path to kubeconfig file. |
| `kong_ingress_kube_context` | `""` | No | Kubeconfig context to target. |
| `kong_ingress_atomic` | `true` | No | Helm atomic install/upgrade with rollback. |
| `kong_ingress_wait` | `true` | No | Wait for chart resources to become ready. |
| `kong_ingress_wait_timeout` | `"10m0s"` | No | Helm wait timeout. |
| `kong_ingress_controller_wait_retries` | `30` | No | Retries for CRD/workload/Service/webhook readiness waits. |
| `kong_ingress_controller_wait_delay` | `10` | No | Delay (seconds) between readiness retries. |
| `kong_ingress_values` | composed | No | Inline Helm values composed from the parameters above. |

Default `kong_ingress_crd_names`:

```yaml
kong_ingress_crd_names:
  - ingressclassparameterses.configuration.konghq.com
  - kongclusterplugins.configuration.konghq.com
  - kongconsumergroups.configuration.konghq.com
  - kongconsumers.configuration.konghq.com
  - kongcustomentities.configuration.konghq.com
  - kongingresses.configuration.konghq.com
  - konglicenses.configuration.konghq.com
  - kongplugins.configuration.konghq.com
  - kongupstreampolicies.configuration.konghq.com
  - kongvaults.configuration.konghq.com
  - tcpingresses.configuration.konghq.com
  - udpingresses.configuration.konghq.com
```

> If you override `kong_ingress_values`, keep `fullnameOverride` aligned with
> `kong_ingress_fullname` so waits and verification target the right resources.

### Tags

- `kong-ingress` – all role tasks
- `preflight` – input validation and IngressClass conflict checks (also runs with `always`)
- `install` – Helm chart install/upgrade
- `configure` – CRD, migration, Deployment, proxy and webhook readiness waits (`crds`, `database`, `webhook` sub-tags)
- `verify` – post-install assertions (`crds`, `webhook` sub-tags)
- `uninstall` – remove Helm release, release secrets, Kong CRDs and namespace

---

## Configuration Examples

### DB-less (default)

```yaml
kong_ingress_database_mode: "dbless"
kong_ingress_install_crds: true
kong_ingress_admission_webhook_enabled: true
```

### Database-backed with external PostgreSQL

```yaml
kong_ingress_database_mode: "database"
kong_ingress_database_host: "postgres.db.svc.cluster.local"
kong_ingress_database_port: 5432
kong_ingress_database_name: "kong"
kong_ingress_database_user: "kong"
kong_ingress_database_password_secret_name: "kong-pg-credentials"
kong_ingress_database_password_secret_key: "password"
```

### Database-backed with bundled PostgreSQL

The upstream chart requires an explicit image because the old default Bitnami
tags are no longer published; supply your own mirror/tag.

```yaml
kong_ingress_database_mode: "database"
kong_ingress_postgresql_enabled: true
kong_ingress_database_name: "kong"
kong_ingress_database_user: "kong"
kong_ingress_postgresql_image_registry: "docker.io"
kong_ingress_postgresql_image_repository: "bitnami/postgresql"
kong_ingress_postgresql_image_tag: "16.4.0-debian-12-r0"
```

### LoadBalancer with MetalLB annotations

```yaml
kong_ingress_proxy_service_type: "LoadBalancer"
kong_ingress_proxy_annotations:
  metallb.universe.tf/address-pool: "public-ingress"
  # or a fixed address:
  # metallb.universe.tf/loadBalancerIPs: "192.168.10.60"
```

### NodePort

```yaml
kong_ingress_proxy_service_type: "NodePort"
kong_ingress_proxy_http_node_port: 30080
kong_ingress_proxy_tls_node_port: 30443
```

### IngressClass and monitoring

```yaml
kong_ingress_ingress_class: "kong"
kong_ingress_ingress_class_default: true
kong_ingress_service_monitor_enabled: true
kong_ingress_service_monitor_labels:
  release: "kube-prometheus-stack"
kong_ingress_service_monitor_interval: "30s"
```

---

## Dependencies

- `roles/base/helm` (`helm_base`) – invoked through `ansible.builtin.include_role` in `tasks/install.yml` and `tasks/uninstall.yml`.

---

## Example Playbook

```yaml
---
- name: Deploy Kong Ingress Controller on Kubernetes
  hosts: localhost
  connection: local
  gather_facts: false

  vars:
    kong_ingress_namespace: "kong"
    kong_ingress_database_mode: "dbless"
    kong_ingress_proxy_service_type: "LoadBalancer"
    kong_ingress_ingress_class_default: false
    kong_ingress_service_monitor_enabled: false

  roles:
    - role: k8s/kong-ingress  # noqa: role-name[path]
```

```bash
ansible-playbook -i inventories/staging/hosts playbooks/k8s/kong-ingress.yml -Dv \
  -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy" \
  --vault-password-file .vault_pass
```

Uninstall (either form):

```bash
ansible-playbook -i inventories/staging/hosts playbooks/k8s/kong-ingress.yml --tags uninstall
# or
ansible-playbook -i inventories/staging/hosts playbooks/k8s/kong-ingress.yml -e "kong_ingress_state=absent"
```

> Set `kong_ingress_uninstall_delete_crds=false` before uninstalling if the Kong
> CRDs are shared with another Kong installation.

---

## What the role does

1. **Preflight** – validates state, pinned chart version, namespace/release/fullname, database mode consistency, CRD list uniqueness, IngressClass settings, proxy exposure/NodePort ranges, monitoring flags, and rejects conflicting default IngressClasses or an IngressClass owned by a different controller.
2. **Install** – detects stale Helm releases (`failed`/`uninstalling`), then calls `helm_base` to register the Kong repository and install/upgrade the pinned chart with values composed from role parameters.
3. **Configure** – waits for:
   - all Kong CRDs to report `Established` (when `kong_ingress_install_crds=true`);
   - the `init-migrations` Job completion in `database` mode;
   - the Kong Deployment (`<fullname>`) to become fully available;
   - proxy Service endpoints (`<fullname>-proxy`);
   - admission webhook Service endpoints (`<fullname>-validation-webhook`) when the webhook is enabled.
4. **Verify** – asserts the Kong Deployment is ready, the proxy Service exists with the configured type, the `IngressClass` exists with the expected controller/default annotation, all Kong CRDs exist, the admission webhook Service/Endpoints/`ValidatingWebhookConfiguration` exist, the Admin API Service is internal `ClusterIP` when enabled, and the metrics Service/`ServiceMonitor` exist.
5. **Uninstall** (`kong_ingress_state=absent` or `--tags uninstall`) – uninstalls the Helm release via `helm_base`, purges leftover release secrets, deletes Kong CRDs by API group suffix (`configuration.konghq.com`) when enabled, and deletes the namespace.

---

## Verification

```bash
kubectl -n kong get pods
kubectl -n kong get deployment,svc
kubectl -n kong get endpoints kong-proxy kong-validation-webhook
kubectl get ingressclass kong -o yaml
kubectl get crd | grep configuration.konghq.com
kubectl get validatingwebhookconfiguration kong-kong-validations
kubectl -n kong get servicemonitor kong  # if enabled
```

---

## License

MIT
