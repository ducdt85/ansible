
# Kubernetes Verify Role

## Purpose

Verify the health and readiness of a Kubernetes cluster
after kubeadm initialization and worker node joining.

## Checks

1. kubectl availability
2. Kubernetes kubeconfig
3. API server readiness
4. Expected Kubernetes node count
5. All Kubernetes nodes Ready
6. System pod readiness
7. Node Pod CIDR assignment
8. Cluster verification summary

## Requirements

- Kubernetes cluster initialized using kubeadm.
- kubectl installed on the control-plane host.
- Valid admin kubeconfig.
- CNI installed before checking node readiness.

## Default Variables

| Variable | Default |
|---|---|
| kubernetes_kubeconfig | /etc/kubernetes/admin.conf |
| kubernetes_verify_node_timeout | 300 |
| kubernetes_verify_system_pods | true |
| kubernetes_verify_api | true |
| kubernetes_verify_networking | true |
| kubernetes_verify_summary | true |
| kubernetes_verify_strict_node_count | true |

## Usage

```yaml
- name: Verify Kubernetes cluster
  hosts: control_plane
  become: true
  roles:
    - kubernetes/verify
```

## Override Variables

```yaml
kubernetes_verify_node_timeout: 600
kubernetes_verify_system_pods: true
kubernetes_verify_networking: true
```

## Execution

```bash
ansible-playbook playbooks/kubernetes.yml \
  -i inventories/lab/hosts.yml \
  --tags verify
```

## Notes

- This role is read-only.
- It does not initialize or modify the cluster.
- System pod checks cover configured namespaces only.
- Pod CIDR assignment does not prove end-to-end network connectivity.
- Run this role after CNI installation and worker joining.
