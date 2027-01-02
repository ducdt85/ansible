# Ansible Role: `ingress_nginx`

## Overview

`ingress_nginx` installs and configures the official [Ingress-NGINX Controller](https://kubernetes.github.io/ingress-nginx/) on an existing Kubernetes cluster via the `ingress-nginx/ingress-nginx` Helm chart. It exposes Kubernetes `Service` objects through `Ingress` and `IngressClass` resources with support for:

- **Admission webhook readiness** (`ingress-nginx-controller-admission`) with explicit `Endpoints` waits and verification.
- **IngressClass management**, including default-class conflict detection before Helm mutates the cluster.
- **Exposure options**: `LoadBalancer` (with optional static IP/class/source ranges), `NodePort` (fixed or allocated ports), and `hostNetwork`/`hostPort` for bare-metal or edge deployments.
- **Monitoring toggles**: controller metrics, metrics Service, and Prometheus Operator `ServiceMonitor` with labels and scrape settings.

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
- A running Kubernetes cluster reachable via `kubeconfig` (`ingress_nginx_kubeconfig` or `KUBECONFIG`).
- RBAC permissions to manage namespaces, Helm releases, `IngressClass`, `ValidatingWebhookConfiguration` and `Service` resources.
- A LoadBalancer implementation (e.g. MetalLB) if `ingress_nginx_service_type` is `LoadBalancer`.
- Prometheus Operator CRDs (`monitoring.coreos.com/v1`) only when `ingress_nginx_service_monitor_enabled` is `true`.

---

## Role Variables

All variables are prefixed with `ingress_nginx_` and defined in `defaults/main.yml`.

| Variable | Default | Required | Description |
| :--- | :--- | :---: | :--- |
| `ingress_nginx_enabled` | `true` | No | Master switch for install/configure/verify/uninstall tasks. |
| `ingress_nginx_state` | `"present"` | No | Desired state: `present` (install/configure/verify) or `absent` (uninstall). |
| `ingress_nginx_uninstall_delete_crds` | `false` | No | Chart ships no CRDs; kept for interface parity. |
| `ingress_nginx_uninstall_delete_namespace` | `true` | No | Delete the namespace on uninstall. |
| `ingress_nginx_uninstall_disable_hook` | `true` | No | Skip chart pre-delete hooks during Helm uninstall. |
| `ingress_nginx_release_name` | `"ingress-nginx"` | No | Helm release name. |
| `ingress_nginx_namespace` | `"ingress-nginx"` | No | Namespace for controller components. |
| `ingress_nginx_fullname` | `"ingress-nginx"` | No | Resource name prefix via chart `fullnameOverride`. |
| `ingress_nginx_chart_repo_name` | `"ingress-nginx"` | No | Helm repository alias. |
| `ingress_nginx_chart_repo_url` | `"https://kubernetes.github.io/ingress-nginx"` | No | Official Helm repository URL. |
| `ingress_nginx_chart_ref` | `"ingress-nginx/ingress-nginx"` | No | Chart reference. |
| `ingress_nginx_chart_version` | `"4.15.1"` | **Yes** | Pinned chart version (must not be empty). |
| `ingress_nginx_kind` | `"Deployment"` | No | Controller workload kind: `Deployment` or `DaemonSet`. |
| `ingress_nginx_replica_count` | `2` | No | Controller replicas for the Deployment workload. |
| `ingress_nginx_ingress_class` | `"nginx"` | No | IngressClass name used by the controller and `Ingress` objects. |
| `ingress_nginx_ingress_class_controller` | `"k8s.io/ingress-nginx"` | No | Value of `IngressClass.spec.controller`. |
| `ingress_nginx_ingress_class_default` | `false` | No | Mark the IngressClass as the cluster default. |
| `ingress_nginx_ingress_class_aliases` | `[]` | No | Additional IngressClass aliases. |
| `ingress_nginx_watch_ingress_without_class` | `false` | No | Process Ingress objects without `ingressClassName` or annotation. |
| `ingress_nginx_service_type` | `"LoadBalancer"` | No | Controller Service type: `LoadBalancer`, `NodePort`, or `ClusterIP`. |
| `ingress_nginx_load_balancer_ip` | `""` | No | Pre-allocated LoadBalancer IP (cloud LB implementations). |
| `ingress_nginx_load_balancer_class` | `""` | No | LoadBalancer class for multi-LB clusters. |
| `ingress_nginx_load_balancer_source_ranges` | `[]` | No | CIDR allow-list for LoadBalancer traffic. |
| `ingress_nginx_external_traffic_policy` | `""` | No | `Local`, `Cluster`, or empty (chart/Kubernetes default). |
| `ingress_nginx_service_annotations` | `{}` | No | Annotations for the controller Service. |
| `ingress_nginx_node_port_http` | `""` | No | Fixed HTTP NodePort (30000-32767) or empty for auto-allocation. |
| `ingress_nginx_node_port_https` | `""` | No | Fixed HTTPS NodePort (30000-32767) or empty for auto-allocation. |
| `ingress_nginx_host_network` | `false` | No | Bind controller pods to the node network namespace. |
| `ingress_nginx_dns_policy` | auto | No | `ClusterFirstWithHostNet` when `host_network` is true, else `ClusterFirst`. |
| `ingress_nginx_host_port_enabled` | `false` | No | Request hostPort for HTTP/HTTPS listeners. |
| `ingress_nginx_host_port_http` | `80` | No | HTTP hostPort value. |
| `ingress_nginx_host_port_https` | `443` | No | HTTPS hostPort value. |
| `ingress_nginx_report_node_internal_ip` | `false` | No | Publish node InternalIP in Ingress status (useful with hostNetwork). |
| `ingress_nginx_admission_webhook_enabled` | `true` | No | Enable validating admission webhook. |
| `ingress_nginx_admission_webhook_failure_policy` | `"Fail"` | No | Webhook failure policy: `Fail` or `Ignore`. |
| `ingress_nginx_metrics_enabled` | `true` | No | Expose controller Prometheus metrics. |
| `ingress_nginx_metrics_service_enabled` | `true` | No | Create the controller metrics Service. |
| `ingress_nginx_service_monitor_enabled` | `false` | No | Create a Prometheus Operator ServiceMonitor (requires metrics). |
| `ingress_nginx_service_monitor_labels` | `{}` | No | Extra labels for ServiceMonitor discovery. |
| `ingress_nginx_service_monitor_namespace` | `""` | No | ServiceMonitor namespace (empty uses release namespace). |
| `ingress_nginx_service_monitor_interval` | `"30s"` | No | ServiceMonitor scrape interval. |
| `ingress_nginx_service_monitor_scrape_timeout` | `"10s"` | No | ServiceMonitor scrape timeout. |
| `ingress_nginx_kubeconfig` | `$KUBECONFIG` | No | Path to kubeconfig file. |
| `ingress_nginx_kube_context` | `""` | No | Kubeconfig context to target. |
| `ingress_nginx_atomic` | `true` | No | Enable Helm atomic install/upgrade with rollback. |
| `ingress_nginx_wait` | `true` | No | Wait for chart resources to become ready. |
| `ingress_nginx_wait_timeout` | `"10m0s"` | No | Helm wait timeout. |
| `ingress_nginx_controller_wait_retries` | `30` | No | Retries for controller/Service/webhook readiness waits. |
| `ingress_nginx_controller_wait_delay` | `10` | No | Delay (seconds) between readiness retries. |
| `ingress_nginx_values` | composed | No | Inline Helm values composed from the parameters above. |

> If you override `ingress_nginx_values`, keep `fullnameOverride` aligned with
> `ingress_nginx_fullname` and preserve the `controller.ingressClassResource`
> settings so preflight, waits and verification target the right resources.

### Tags

- `ingress-nginx` – all role tasks
- `preflight` – input validation and IngressClass conflict checks (also runs with `always`)
- `install` – Helm chart install/upgrade
- `configure` – controller/Service/admission webhook readiness waits
- `verify` – post-install assertions
- `uninstall` – remove Helm release, release secrets and namespace

---

## Exposure Examples

### LoadBalancer with a static IP

```yaml
ingress_nginx_service_type: "LoadBalancer"
ingress_nginx_load_balancer_ip: "192.168.10.50"
ingress_nginx_load_balancer_source_ranges:
  - "10.0.0.0/8"
ingress_nginx_service_annotations:
  service.beta.kubernetes.io/aws-load-balancer-type: "nlb"
```

### NodePort

```yaml
ingress_nginx_service_type: "NodePort"
ingress_nginx_node_port_http: 30080
ingress_nginx_node_port_https: 30443
```

### hostNetwork (bare-metal / edge)

```yaml
ingress_nginx_kind: "DaemonSet"
ingress_nginx_host_network: true
ingress_nginx_host_port_enabled: true
ingress_nginx_service_type: "ClusterIP"
ingress_nginx_report_node_internal_ip: true
# ingress_nginx_dns_policy automatically becomes ClusterFirstWithHostNet
```

### Default IngressClass and monitoring

```yaml
ingress_nginx_ingress_class: "nginx"
ingress_nginx_ingress_class_default: true
ingress_nginx_metrics_enabled: true
ingress_nginx_service_monitor_enabled: true
ingress_nginx_service_monitor_labels:
  release: "kube-prometheus-stack"
ingress_nginx_service_monitor_interval: "30s"
ingress_nginx_service_monitor_scrape_timeout: "10s"
```

---

## Dependencies

- `roles/base/helm` (`helm_base`) – invoked through `ansible.builtin.include_role` in `tasks/install.yml` and `tasks/uninstall.yml`.

---

## Example Playbook

```yaml
---
- name: Deploy Ingress-NGINX Controller on Kubernetes
  hosts: localhost
  connection: local
  gather_facts: false

  vars:
    ingress_nginx_namespace: "ingress-nginx"
    ingress_nginx_service_type: "LoadBalancer"
    ingress_nginx_ingress_class_default: false
    ingress_nginx_metrics_enabled: true
    ingress_nginx_service_monitor_enabled: false

  roles:
    - role: k8s/ingress-nginx  # noqa: role-name[path]
```

```bash
ansible-playbook -i inventories/staging/hosts playbooks/k8s/ingress-nginx.yml -Dv \
  -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy" \
  --vault-password-file .vault_pass
```

Uninstall (either form):

```bash
ansible-playbook -i inventories/staging/hosts playbooks/k8s/ingress-nginx.yml --tags uninstall
# or
ansible-playbook -i inventories/staging/hosts playbooks/k8s/ingress-nginx.yml -e "ingress_nginx_state=absent"
```

---

## What the role does

1. **Preflight** – validates state, pinned chart version, namespace, release/fullname, IngressClass settings, workload kind, service type, exposure/monitoring flags, NodePort ranges, and rejects conflicting default IngressClasses or an IngressClass owned by a different controller.
2. **Install** – detects stale Helm releases (`failed`/`uninstalling`), then calls `helm_base` to register the official repository and install/upgrade the pinned chart with values composed from role parameters.
3. **Configure** – waits for the controller `Deployment` (or `DaemonSet` when `ingress_nginx_kind: DaemonSet`), the controller Service endpoints, and the admission webhook Service endpoints (`<fullname>-controller-admission`) when the webhook is enabled.
4. **Verify** – asserts the controller workload is ready, the controller Service exists, the `IngressClass` exists with the expected controller and default annotation, the admission webhook Service/Endpoints/`ValidatingWebhookConfiguration` exist, and the metrics Service/`ServiceMonitor` exist when enabled.
5. **Uninstall** (`ingress_nginx_state=absent` or `--tags uninstall`) – uninstalls the Helm release via `helm_base` (hooks disabled by default), purges leftover release secrets, and deletes the namespace. Cluster-scoped resources owned by the release (`IngressClass`, `ValidatingWebhookConfiguration`, `ClusterRole`) are removed by Helm.

---

## Verification

```bash
kubectl -n ingress-nginx get pods
kubectl -n ingress-nginx get deployment,daemonset,svc ingress-nginx-controller
kubectl -n ingress-nginx get endpoints ingress-nginx-controller ingress-nginx-controller-admission
kubectl get ingressclass nginx -o yaml
kubectl get validatingwebhookconfiguration ingress-nginx-admission
kubectl -n ingress-nginx get servicemonitor ingress-nginx-controller  # if enabled
```

---

## License

MIT
