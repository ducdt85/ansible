# Ansible Role: `haproxy_ingress`

## Overview

`haproxy_ingress` installs and configures the official [HAProxy Kubernetes Ingress Controller](https://www.haproxy.com/documentation/kubernetes-ingress/) on an existing Kubernetes cluster via the `haproxytech/kubernetes-ingress` Helm chart, exposing Kubernetes `Service` objects through `Ingress` resources.

The role delegates all Helm repository and chart lifecycle operations to the reusable `helm_base` role and applies optional extra `ConfigMap` resources with the `kubernetes.core` collection. Every task is idempotent and safe to re-run.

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
  (`haproxy_ingress_kubeconfig` or `KUBECONFIG`).
- RBAC permissions to manage namespaces, Helm releases, `IngressClass` and `ConfigMap` resources.
- A LoadBalancer implementation (e.g. MetalLB) if `controller.service.type` is `LoadBalancer`.

---

## Role Variables

All variables are prefixed with `haproxy_ingress_` and defined in `defaults/main.yml`.

| Variable | Default | Required | Description |
| :--- | :--- | :---: | :--- |
| `haproxy_ingress_enabled` | `true` | No | Master switch to run install/configure/verify/uninstall tasks. |
| `haproxy_ingress_state` | `"present"` | No | Desired state: `present` (install/configure/verify) or `absent` (uninstall). |
| `haproxy_ingress_uninstall_delete_crds` | `false` | No | Chart ships no CRDs; kept for interface parity. |
| `haproxy_ingress_uninstall_delete_namespace` | `true` | No | On uninstall, delete the namespace. |
| `haproxy_ingress_uninstall_disable_hook` | `true` | No | Skip chart pre-delete hook Jobs during Helm uninstall. |
| `haproxy_ingress_release_name` | `"haproxy-ingress"` | No | Helm release name. |
| `haproxy_ingress_namespace` | `"haproxy-controller"` | No | Namespace for controller components and ConfigMaps. |
| `haproxy_ingress_fullname` | `"haproxy-ingress"` | No | Resource name prefix (Deployment/Service) set via chart `fullnameOverride`. |
| `haproxy_ingress_chart_repo_name` | `"haproxytech"` | No | Helm repository alias. |
| `haproxy_ingress_chart_repo_url` | `"https://haproxytech.github.io/helm-charts"` | No | Helm repository URL. |
| `haproxy_ingress_chart_ref` | `"haproxytech/kubernetes-ingress"` | No | Chart reference. |
| `haproxy_ingress_chart_version` | `"1.58.3"` | **Yes** | Pinned chart version (must not be empty). |
| `haproxy_ingress_ingress_class` | `"haproxy"` | No | IngressClass name used by the controller and `Ingress` objects. |
| `haproxy_ingress_values` | see below | No | Inline Helm values merged into the release. |
| `haproxy_ingress_kubeconfig` | `$KUBECONFIG` | No | Path to kubeconfig file. |
| `haproxy_ingress_kube_context` | `""` | No | Kubeconfig context to target. |
| `haproxy_ingress_atomic` | `true` | No | Enable Helm atomic install/upgrade with rollback. |
| `haproxy_ingress_wait` | `true` | No | Wait for chart resources to become ready. |
| `haproxy_ingress_wait_timeout` | `"10m0s"` | No | Helm wait timeout. |
| `haproxy_ingress_controller_wait_retries` | `30` | No | Retries when waiting for controller/service readiness. |
| `haproxy_ingress_controller_wait_delay` | `10` | No | Delay (seconds) between readiness retries. |
| `haproxy_ingress_extra_config_maps` | `[]` | No | Optional list of `ConfigMap` definitions. |

Default `haproxy_ingress_values`:

```yaml
haproxy_ingress_values:
  fullnameOverride: "{{ haproxy_ingress_fullname }}"
  controller:
    replicaCount: 2
    service:
      type: LoadBalancer
    ingressClass: "{{ haproxy_ingress_ingress_class }}"
    ingressClassResource:
      name: "{{ haproxy_ingress_ingress_class }}"
```

> If you override `haproxy_ingress_values`, keep `fullnameOverride` consistent
> with `haproxy_ingress_fullname` so readiness checks target the right resources.

### Tags

- `haproxy_ingress` – all role tasks
- `preflight` – input validation (also runs with `always`)
- `install` – Helm chart install/upgrade
- `configure` – readiness waits and `ConfigMap` management (`configmaps` for ConfigMaps only)
- `verify` – post-install assertions
- `uninstall` – remove Helm release, release secrets and namespace

### `haproxy_ingress_extra_config_maps` item schema

```yaml
haproxy_ingress_extra_config_maps:
  - name: "haproxy-error-pages"   # Required, unique, valid K8s resource name
    data:                         # Required, non-empty mapping of string values
      "503.http": "<html>...</html>"
```

---

## Dependencies

- `roles/base/helm` (`helm_base`) – invoked through `ansible.builtin.include_role` in `tasks/install.yml`.

---

## Example Playbook

```yaml
---
- name: Deploy HAProxy Ingress Controller on Kubernetes
  hosts: localhost
  connection: local
  gather_facts: false

  vars:
    haproxy_ingress_values:
      fullnameOverride: "haproxy-ingress"
      controller:
        replicaCount: 2
        service:
          type: LoadBalancer
        ingressClass: "haproxy"
        ingressClassResource:
          name: "haproxy"

    haproxy_ingress_extra_config_maps:
      - name: "haproxy-error-pages"
        data:
          "503.http": "<html><body><h1>Service Unavailable</h1></body></html>"

  roles:
    - role: k8s/haproxy_ingress  # noqa: role-name[path]
```

```bash
ansible-playbook -i inventories/staging/hosts playbooks/k8s/haproxy_ingress.yml -Dv \
  -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy" \
  --vault-password-file .vault_pass
```

Uninstall (either form):

```bash
ansible-playbook -i inventories/staging/hosts playbooks/k8s/haproxy_ingress.yml --tags uninstall
# or
ansible-playbook -i inventories/staging/hosts playbooks/k8s/haproxy_ingress.yml -e "haproxy_ingress_state=absent"
```

---

## What the role does

1. **Preflight** – validates state, chart version, namespace, release name, fullname, ingress class and `haproxy_ingress_extra_config_maps`.
2. **Install** – detects stale Helm releases (`failed`/`uninstalling`), then calls `helm_base` to add the HAProxy Technologies repository and install/upgrade the pinned chart.
3. **Configure** – waits for the controller Deployment and Service endpoints, applies one `ConfigMap` per configured item, and removes obsolete Ansible-managed ConfigMaps.
4. **Verify** – asserts the controller Deployment is ready, the Service and IngressClass exist, and optional ConfigMaps were created.
5. **Uninstall** (`haproxy_ingress_state=absent` or `--tags uninstall`) – uninstalls the Helm release via `helm_base` (hooks disabled by default), purges leftover release secrets and deletes the namespace.

---

## Verification

```bash
kubectl -n haproxy-controller get pods
kubectl -n haproxy-controller get deployment haproxy-ingress
kubectl -n haproxy-controller get svc haproxy-ingress
kubectl get ingressclass haproxy
kubectl -n haproxy-controller get configmaps
```

---

## License

MIT
