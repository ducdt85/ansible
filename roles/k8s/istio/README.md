# Ansible Role: `istio`

## Overview

`istio` installs and configures the Istio core **sidecar mesh** on an existing Kubernetes cluster via the official Istio Helm charts:

1. `istio/base` – Istio CRDs and shared resources
2. `istio/istiod` – control plane
3. `istio/gateway` – optional ingress gateway

Scope is intentionally limited to the core sidecar mesh: Ambient Mode (`istio-cni`, `ztunnel`) and observability addons (Kiali, Prometheus, Grafana) are **not** installed.

The role performs an ordered multi-chart deployment with explicit readiness gates between stages, including CRD `Established` checks and webhook CA bundle / endpoint readiness for `istio-sidecar-injector`, `istio-validator-<namespace>` and `istiod-default-validator`. All Helm operations are delegated to the reusable `base/helm` role and every task is idempotent.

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
- A running Kubernetes cluster reachable via `kubeconfig` (`istio_kubeconfig` or `KUBECONFIG`).
- RBAC permissions to manage namespaces, Helm releases, Istio CRDs, `MutatingWebhookConfiguration`, `ValidatingWebhookConfiguration` and `Service` resources.
- A LoadBalancer implementation (e.g. MetalLB) if `istio_gateway_service_type` is `LoadBalancer`.

---

## Role Variables

All variables are prefixed with `istio_` and defined in `defaults/main.yml`.

| Variable | Default | Required | Description |
| :--- | :--- | :---: | :--- |
| `istio_enabled` | `true` | No | Master switch for install/configure/verify/uninstall tasks. |
| `istio_state` | `"present"` | No | Desired state: `present` or `absent` (uninstall). |
| `istio_uninstall_delete_crds` | `true` | No | Delete Istio CRDs (`*.istio.io`) on uninstall. |
| `istio_uninstall_delete_namespace` | `true` | No | Delete control-plane and gateway namespaces on uninstall. |
| `istio_uninstall_disable_hook` | `true` | No | Skip chart pre-delete hooks during Helm uninstall. |
| `istio_chart_repo_name` | `"istio"` | No | Helm repository alias. |
| `istio_chart_repo_url` | `"https://istio-release.storage.googleapis.com/charts"` | No | Official Istio Helm repository URL. |
| `istio_chart_version` | `"1.32.2"` | **Yes** | Pinned chart version shared by base, istiod and gateway. |
| `istio_base_chart_ref` | `"istio/base"` | No | Base chart reference. |
| `istio_istiod_chart_ref` | `"istio/istiod"` | No | Control-plane chart reference. |
| `istio_gateway_chart_ref` | `"istio/gateway"` | No | Ingress gateway chart reference. |
| `istio_namespace` | `"istio-system"` | No | Control-plane namespace (`istio-system`). |
| `istio_base_release_name` | `"istio-base"` | No | Helm release name for the base chart. |
| `istio_istiod_release_name` | `"istiod"` | No | Helm release name for the istiod chart. |
| `istio_gateway_enabled` | `true` | No | Enable/disable the ingress gateway stage. |
| `istio_gateway_namespace` | `"istio-ingress"` | No | Namespace for the ingress gateway. |
| `istio_gateway_release_name` | `"istio-ingressgateway"` | No | Helm release/resource name for the ingress gateway. |
| `istio_crd_names` | see below | No | Istio CRDs awaited as `Established` before istiod deploys. |
| `istio_mesh_config` | `{}` | No | `meshConfig` overrides merged into chart defaults. |
| `istio_sidecar_resources` | see below | No | Default sidecar proxy resource requests/limits (`global.proxy.resources`). |
| `istio_istiod_resources` | see below | No | istiod control-plane resource requests/limits. |
| `istio_gateway_service_type` | `"LoadBalancer"` | No | Gateway Service type: `LoadBalancer`, `NodePort`, or `ClusterIP`. |
| `istio_gateway_service_annotations` | `{}` | No | Gateway Service annotations (e.g. MetalLB). |
| `istio_gateway_load_balancer_ip` | `""` | No | Pre-allocated LoadBalancer IP (requires `LoadBalancer`). |
| `istio_gateway_load_balancer_class` | `""` | No | LoadBalancer class (requires `LoadBalancer`). |
| `istio_gateway_load_balancer_source_ranges` | `[]` | No | CIDR allow-list for LoadBalancer traffic. |
| `istio_gateway_external_traffic_policy` | `""` | No | `Local`, `Cluster`, or empty (Kubernetes default). |
| `istio_gateway_http_port` | `80` | No | Gateway HTTP Service port. |
| `istio_gateway_https_port` | `443` | No | Gateway HTTPS Service port. |
| `istio_gateway_http_node_port` | `""` | No | Fixed HTTP NodePort (30000-32767) or empty for auto. |
| `istio_gateway_https_node_port` | `""` | No | Fixed HTTPS NodePort (30000-32767) or empty for auto. |
| `istio_gateway_replica_count` | `2` | No | Gateway replicas when autoscaling is disabled. |
| `istio_gateway_autoscaling_enabled` | `false` | No | Enable the gateway HorizontalPodAutoscaler. |
| `istio_gateway_resources` | see below | No | Gateway proxy resource requests/limits. |
| `istio_base_values` | composed | No | Inline Helm values for the base chart. |
| `istio_istiod_values` | composed | No | Inline Helm values for the istiod chart. |
| `istio_gateway_values` | composed | No | Inline Helm values for the gateway chart. |
| `istio_helm_releases` | composed | No | Release/namespace list used by stale-release checks and cleanup. |
| `istio_kubeconfig` | `$KUBECONFIG` | No | Path to kubeconfig file. |
| `istio_kube_context` | `""` | No | Kubeconfig context to target. |
| `istio_atomic` | `true` | No | Helm atomic install/upgrade with rollback. |
| `istio_wait` | `true` | No | Wait for chart resources to become ready. |
| `istio_wait_timeout` | `"10m0s"` | No | Helm wait timeout. |
| `istio_wait_retries` | `30` | No | Retries for CRD/istiod/webhook/gateway readiness waits. |
| `istio_wait_delay` | `10` | No | Delay (seconds) between readiness retries. |

Default `istio_crd_names`:

```yaml
istio_crd_names:
  - authorizationpolicies.security.istio.io
  - destinationrules.networking.istio.io
  - envoyfilters.networking.istio.io
  - gateways.networking.istio.io
  - peerauthentications.security.istio.io
  - proxyconfigs.networking.istio.io
  - requestauthentications.security.istio.io
  - serviceentries.networking.istio.io
  - sidecars.networking.istio.io
  - telemetries.telemetry.istio.io
  - trafficextensions.extensions.istio.io
  - virtualservices.networking.istio.io
  - wasmplugins.extensions.istio.io
  - workloadentries.networking.istio.io
  - workloadgroups.networking.istio.io
```

Default resource variables:

```yaml
istio_sidecar_resources:
  requests:
    cpu: "100m"
    memory: "128Mi"
  limits:
    cpu: "2000m"
    memory: "1024Mi"

istio_istiod_resources:
  requests:
    cpu: "500m"
    memory: "2048Mi"
```

> The role targets the default Istio revision (`revision: ""` / `defaultRevision: default`),
> which produces the resource names used by readiness and verification tasks
> (`istiod`, `istio-sidecar-injector`, `istio-validator-<namespace>`,
> `istiod-default-validator`). If you override `istio_base_values` or
> `istio_istiod_values` with a custom revision, update those checks accordingly.

### Tags

- `istio` – all role tasks
- `preflight` – input validation (also runs with `always`)
- `install` – ordered multi-chart install (`base`, `istiod`, `gateway`, `crds`, `webhook` sub-tags)
- `configure` – idempotent readiness waits (`crds`, `webhook`, `gateway` sub-tags)
- `verify` – post-install assertions (`crds`, `webhook`, `gateway` sub-tags)
- `uninstall` – remove gateway, istiod and base releases, release secrets, CRDs and namespaces (`gateway`, `istiod`, `base` sub-tags)

---

## Configuration Examples

### Sidecar mesh only (no ingress gateway)

```yaml
istio_namespace: "istio-system"
istio_gateway_enabled: false
istio_chart_version: "1.32.2"
```

### Ingress gateway with MetalLB annotations

```yaml
istio_gateway_enabled: true
istio_gateway_namespace: "istio-ingress"
istio_gateway_service_type: "LoadBalancer"
istio_gateway_service_annotations:
  metallb.universe.tf/address-pool: "public-ingress"
  # or a fixed address:
  # metallb.universe.tf/loadBalancerIPs: "192.168.10.70"
```

### Ingress gateway with NodePort

```yaml
istio_gateway_service_type: "NodePort"
istio_gateway_http_node_port: 30080
istio_gateway_https_node_port: 30443
```

### meshConfig and resource overrides

```yaml
istio_mesh_config:
  accessLogFile: "/dev/stdout"
  enablePrometheusMerge: true
  defaultConfig:
    holdApplicationUntilProxyStarts: true

istio_sidecar_resources:
  requests:
    cpu: "50m"
    memory: "64Mi"
  limits:
    cpu: "1000m"
    memory: "512Mi"

istio_istiod_resources:
  requests:
    cpu: "500m"
    memory: "2048Mi"
  limits:
    cpu: "2000m"
    memory: "4096Mi"
```

---

## Dependencies

- `roles/base/helm` (`helm_base`) – invoked through `ansible.builtin.include_role` once per chart in `tasks/install.yml` and `tasks/uninstall.yml`.

---

## Example Playbook

```yaml
---
- name: Deploy Istio core sidecar mesh on Kubernetes
  hosts: localhost
  connection: local
  gather_facts: false

  vars:
    istio_namespace: "istio-system"
    istio_chart_version: "1.32.2"
    istio_gateway_enabled: true
    istio_gateway_namespace: "istio-ingress"
    istio_gateway_service_type: "LoadBalancer"
    istio_gateway_service_annotations:
      metallb.universe.tf/address-pool: "public-ingress"

  roles:
    - role: k8s/istio  # noqa: role-name[path]
```

```bash
ansible-playbook -i inventories/staging/hosts playbooks/k8s/istio.yml -Dv \
  -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy" \
  --vault-password-file .vault_pass
```

Uninstall (either form):

```bash
ansible-playbook -i inventories/staging/hosts playbooks/k8s/istio.yml --tags uninstall
# or
ansible-playbook -i inventories/staging/hosts playbooks/k8s/istio.yml -e "istio_state=absent"
```

---

## What the role does

1. **Preflight** – validates state, pinned chart version, release names, namespaces, CRD list uniqueness, mesh/sidecar/istiod resource mappings, gateway exposure/NodePort/load-balancer settings, and uninstall flags.
2. **Install (ordered)** –
   - detects stale `failed`/`uninstalling` Helm releases for `istio-base`, `istiod` and the gateway release;
   - deploys `istio/base` via `helm_base`, then waits for all `istio_crd_names` CRDs to report `Established`;
   - deploys `istio/istiod` via `helm_base`, then waits for the `istiod` Deployment, its Service endpoints, and non-empty CA bundles on `istio-sidecar-injector`, `istio-validator-<namespace>` and `istiod-default-validator` before proceeding;
   - deploys the optional `istio/gateway` chart via `helm_base` only after the webhooks are ready.
3. **Configure** – repeats idempotent readiness waits for CRDs, istiod, webhook CA bundles, gateway Deployment and gateway Service endpoints.
4. **Verify** – asserts all Istio CRDs exist, istiod Deployment is available, istiod Service exists, all three webhook configurations exist with patched CA bundles, and (when enabled) the gateway Deployment is available and its Service type matches configuration.
5. **Uninstall** (`istio_state=absent` or `--tags uninstall`) – uninstalls the gateway, istiod and base releases in reverse order via `helm_base`, purges leftover release secrets, deletes Istio CRDs (`*.istio.io`) when enabled, and deletes the control-plane/gateway namespaces.

---

## Verification

```bash
kubectl -n istio-system get deploy,svc istiod
kubectl -n istio-system get endpoints istiod
kubectl get crd | grep '\.istio\.io'
kubectl get mutatingwebhookconfiguration istio-sidecar-injector -o jsonpath='{.webhooks[0].clientConfig.caBundle}' | wc -c
kubectl get validatingwebhookconfiguration istio-validator-istio-system
kubectl get validatingwebhookconfiguration istiod-default-validator
kubectl -n istio-ingress get deploy,svc istio-ingressgateway
kubectl -n istio-ingress get endpoints istio-ingressgateway
```

---

## License

MIT
