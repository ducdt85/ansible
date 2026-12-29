# Ansible Role: `cert_manager`

## Overview

`cert_manager` installs and configures [cert-manager](https://cert-manager.io/) v1.22.0 on an existing Kubernetes cluster via the official Jetstack Helm chart, providing automatic TLS certificate issuance and renewal. After installation it can optionally apply ACME `ClusterIssuer` resources.

The role delegates all Helm repository and chart lifecycle operations to the reusable `helm_base` role and applies cert-manager custom resources with the `kubernetes.core` collection. Every task is idempotent and safe to re-run.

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
  (`cert_manager_kubeconfig` or `KUBECONFIG`).
- RBAC permissions to manage namespaces, Helm releases, CRDs and
  `cert-manager.io` resources.
- An Ingress controller or DNS provider configured to satisfy ACME challenges
  when using `ClusterIssuer` `http01`/`dns01` solvers.

---

## Role Variables

All variables are prefixed with `cert_manager_` and defined in `defaults/main.yml`.

| Variable | Default | Required | Description |
| :--- | :--- | :---: | :--- |
| `cert_manager_enabled` | `true` | No | Master switch to run install/configure/verify tasks. |
| `cert_manager_release_name` | `"cert-manager"` | No | Helm release name. |
| `cert_manager_namespace` | `"cert-manager"` | No | Namespace for cert-manager components. |
| `cert_manager_chart_repo_name` | `"jetstack"` | No | Helm repository alias. |
| `cert_manager_chart_repo_url` | `"https://charts.jetstack.io"` | No | Helm repository URL. |
| `cert_manager_chart_ref` | `"jetstack/cert-manager"` | No | Chart reference. |
| `cert_manager_chart_version` | `"v1.22.0"` | **Yes** | Pinned chart version (must not be empty). |
| `cert_manager_values` | `{crds.enabled: true}` | No | Inline Helm values merged into the release. |
| `cert_manager_kubeconfig` | `$KUBECONFIG` | No | Path to kubeconfig file. |
| `cert_manager_kube_context` | `""` | No | Kubeconfig context to target. |
| `cert_manager_atomic` | `true` | No | Enable Helm atomic install/upgrade with rollback. |
| `cert_manager_wait` | `true` | No | Wait for chart resources to become ready. |
| `cert_manager_wait_timeout` | `"10m0s"` | No | Helm wait timeout. |
| `cert_manager_controller_wait_retries` | `30` | No | Retries when waiting for controller/webhook readiness. |
| `cert_manager_controller_wait_delay` | `10` | No | Delay (seconds) between readiness retries. |
| `cert_manager_cluster_issuers` | `[]` | No | Optional list of ACME `ClusterIssuer` definitions. |

> `cert_manager_values` keeps `crds.enabled: true` so CRDs are installed by
> the chart. If you override this dict, keep `crds.enabled: true` (or install
> CRDs separately) or the `ClusterIssuer` apply step will fail.

### `cert_manager_cluster_issuers` item schema

```yaml
cert_manager_cluster_issuers:
  - name: "letsencrypt-prod"                      # Required, unique
    email: "admin@example.com"                    # Required, ACME account email
    server: "https://acme-v02.api.letsencrypt.org/directory"  # Required
    private_key_secret_name: "letsencrypt-prod-account-key"   # Optional
    solvers:                                      # Required, non-empty list
      - http01:
          ingress:
            ingressClassName: haproxy
```

---

## Dependencies

- `roles/base/helm` (`helm_base`) – invoked through `ansible.builtin.include_role` in `tasks/install.yml`.

---

## Example Playbook

```yaml
---
- name: Deploy cert-manager on Kubernetes
  hosts: localhost
  connection: local
  gather_facts: false

  vars:
    cert_manager_namespace: "cert-manager"
    cert_manager_chart_version: "v1.22.0"

    cert_manager_cluster_issuers:
      - name: "letsencrypt-prod"
        email: "admin@example.com"
        server: "https://acme-v02.api.letsencrypt.org/directory"
        solvers:
          - http01:
              ingress:
                ingressClassName: haproxy

  roles:
    - role: k8s/cert_manager  # noqa: role-name[path]
```

```bash
ansible-playbook -i inventories/staging/hosts playbooks/k8s/cert_manager.yml -Dv \
  -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy" \
  --vault-password-file .vault_pass
```

---

## What the role does

1. **Preflight** – validates chart version, namespace, release name and `cert_manager_cluster_issuers`.
2. **Install** – calls `helm_base` to add the Jetstack repository and install/upgrade the pinned chart with CRDs enabled.
3. **Configure** – waits for the controller, webhook and cainjector Deployments plus webhook endpoints, then applies one `ClusterIssuer` per configured item.
4. **Verify** – asserts all three Deployments have available replicas and configured `ClusterIssuer` resources exist.

---

## Verification

```bash
kubectl -n cert-manager get pods
kubectl -n cert-manager get deployment cert-manager cert-manager-webhook cert-manager-cainjector
kubectl get clusterissuers.cert-manager.io
kubectl get crds | grep cert-manager.io
```

---

## License

MIT
