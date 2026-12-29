# Ansible Role: `metallb`

## Overview

`metallb` installs and configures [MetalLB](https://metallb.universe.tf/) on an existing Kubernetes cluster via the official Helm chart, enabling Kubernetes `Service` objects of type `LoadBalancer` to receive External IPs on bare-metal or VM infrastructure.

The role delegates all Helm repository and chart lifecycle operations to the reusable `helm_base` role and applies MetalLB custom resources (`IPAddressPool`, `L2Advertisement`) with the `kubernetes.core` collection. Every task is idempotent and safe to re-run.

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
  (`metallb_kubeconfig` or `KUBECONFIG`).
- RBAC permissions to manage namespaces, Helm releases and `metallb.io` CRDs.

---

## Role Variables

All variables are prefixed with `metallb_` and defined in `defaults/main.yml`.

| Variable | Default | Required | Description |
| :--- | :--- | :---: | :--- |
| `metallb_enabled` | `true` | No | Master switch to run install/configure/verify tasks. |
| `metallb_release_name` | `"metallb"` | No | Helm release name. |
| `metallb_namespace` | `"metallb-system"` | No | Namespace for MetalLB components and CRs. |
| `metallb_chart_repo_name` | `"metallb"` | No | Helm repository alias. |
| `metallb_chart_repo_url` | `"https://metallb.github.io/metallb"` | No | Helm repository URL. |
| `metallb_chart_ref` | `"metallb/metallb"` | No | Chart reference. |
| `metallb_chart_version` | `"0.14.9"` | **Yes** | Pinned chart version (must not be empty). |
| `metallb_values` | `{}` | No | Inline Helm values merged into the release. |
| `metallb_kubeconfig` | `$KUBECONFIG` | No | Path to kubeconfig file. |
| `metallb_kube_context` | `""` | No | Kubeconfig context to target. |
| `metallb_atomic` | `true` | No | Enable Helm atomic install/upgrade with rollback. |
| `metallb_wait` | `true` | No | Wait for chart resources to become ready. |
| `metallb_wait_timeout` | `"10m0s"` | No | Helm wait timeout. |
| `metallb_controller_wait_retries` | `30` | No | Retries when waiting for controller/webhook readiness. |
| `metallb_controller_wait_delay` | `10` | No | Delay (seconds) between readiness retries. |
| `metallb_ip_pools` | `default-pool: 192.168.1.240-192.168.1.250` | **Yes** | List of `IPAddressPool` definitions. Must be non-empty. |
| `metallb_mode` | `"l2"` | No | MetalLB mode: `l2` (creates `L2Advertisement`) or `bgp`. |

### `metallb_ip_pools` item schema

```yaml
metallb_ip_pools:
  - name: "default-pool"          # Required, unique, valid K8s resource name
    addresses:                  # Required, one or more IP / CIDR / start-end ranges
      - "192.168.1.240-192.168.1.250"
    auto_assign: true           # Optional, default true
    avoid_buggy_ips: false      # Optional, default false
    interfaces: []              # Optional, restrict L2 announcements to interfaces
    node_selector: {}           # Optional, restrict L2 announcements to nodes
```

---

## Dependencies

- `roles/base/helm` (`helm_base`) – invoked through `ansible.builtin.include_role` in `tasks/install.yml`.

---

## Example Playbook

```bash
---
- name: Deploy MetalLB LoadBalancer for Kubernetes
  hosts: localhost
  gather_facts: false

  vars:
    metallb_ip_pools:
      - name: "default-pool"
        addresses:
          - "192.168.1.240-192.168.1.250"

  roles:
    - role: k8s/metallb

ansible-playbook -i inventories/staging/hosts playbooks/k8s/metallb.yml -Dv -e "ansible_ssh_pass=autodeploy ansible_become_pass=autodeploy"   --vault-password-file .vault_pass 2>&1    
```

---

## What the role does

1. **Preflight** – validates `metallb_ip_pools`, `metallb_mode`, chart version and namespace.
2. **Install** – calls `helm_base` to add the MetalLB repository and install/upgrade the pinned chart.
3. **Configure** – waits for the `metallb-controller` Deployment and webhook endpoint, then applies one `IPAddressPool` per pool and (in `l2` mode) one `L2Advertisement` per pool.
4. **Verify** – asserts the custom resources exist in the target namespace.

---

## Verification

```bash
kubectl -n metallb-system get pods
kubectl get ipaddresspools.metallb.io -n metallb-system
kubectl get l2advertisements.metallb.io -n metallb-system
```

---

## License

MIT
