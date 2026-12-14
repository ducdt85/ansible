# Kubernetes Role

Deploys production-ready Kubernetes clusters using **kubeadm** with **Calico CNI**.

## Quick Start

```bash
# Deploy full cluster (control-plane + workers)
ansible-playbook -i inventories/staging/hosts playbooks/kubernetes.yml \
  -e "ansible_ssh_pass=vagrant ansible_become_pass=vagrant" \
  --vault-password-file .vault_pass

# Deploy only control-plane
ansible-playbook -i inventories/staging/hosts playbooks/kubernetes.yml --tags control-plane \
  -e "ansible_ssh_pass=vagrant ansible_become_pass=vagrant" \
  --vault-password-file .vault_pass

# Deploy only workers
ansible-playbook -i inventories/staging/hosts playbooks/kubernetes.yml --tags workers \
  -e "ansible_ssh_pass=vagrant ansible_become_pass=vagrant" \
  --vault-password-file .vault_pass

# Dry run
ansible-playbook -i inventories/staging/hosts playbooks/kubernetes.yml --check \
  -e "ansible_ssh_pass=vagrant ansible_become_pass=vagrant" \
  --vault-password-file .vault_pass
```

## Inventory Structure

```
inventories/
├── staging/
│   ├── hosts                          # Host definitions
│   └── group_vars/
│       ├── k8s_cluster.yml           # Cluster variables (YAML)
│       └── vault.yml                 # Secrets (encrypted with ansible-vault)
└── production/
    ├── hosts
    └── group_vars/
        ├── k8s_cluster.yml
        └── vault.yml
```

## Staging Inventory Example

**`inventories/staging/hosts`**
```ini
[k8s_control_plane]
k8s-master-1 ansible_host=192.168.56.11 

[k8s_workers]
k8s-worker-1 ansible_host=192.168.56.21 
k8s-worker-2 ansible_host=192.168.56.22 
k8s-worker-3 ansible_host=192.168.56.23 

[k8s_cluster:children]
k8s_control_plane
k8s_workers

[staging:children]
k8s_cluster
```

**`inventories/staging/group_vars/k8s_cluster.yml`**
```yaml
kubernetes_version: "1.30"
kubernetes_repo_version: "v1.30"
control_plane_endpoint: "192.168.56.11"
control_plane_endpoint_port: 6443

# Calico CNI
cni: "calico"
calico_version: "v3.28"
calico_ipv4pool_cidr: "10.244.0.0/16"
calico_ipv4pool_ipip_mode: "Always"
calico_vxlan_mode: "Never"
calico_mtu: 1440

pod_network_cidr: "10.244.0.0/16"
service_cidr: "10.96.0.0/12"
dns_domain: "cluster.local"

metrics_server_enabled: true
local_path_provisioner_enabled: true
nginx_ingress_enabled: true
cert_manager_enabled: true

cert_extra_sans:
  - "k8s-master-1"
  - "192.168.56.11"

feature_gates:
  RotateKubeletServerCertificate: true
kubernetes_hold_packages: true
```

**`inventories/staging/group_vars/vault.yml`** (encrypt with `ansible-vault`)
```yaml
ansible_ssh_pass: "vagrant"
ansible_become_pass: "vagrant"
# deploy_ssh_keys:
#   - "ssh-ed25519 AAAAC3... user@host"
```

## Production Inventory

Same structure as staging but:
- 3 control-plane nodes (HA)
- `control_plane_endpoint`: Load balancer VIP/DNS (e.g., `k8s-api.example.com`)
- `cert_extra_sans` includes all control-plane hostnames + LB IP
- `calico_typha_enabled: true` for scale

## Key Variables

| Variable | Description | Default |
|----------|-------------|---------|
| `kubernetes_version` | K8s version (no 'v') | `1.30` |
| `cni` | CNI plugin | `calico` |
| `control_plane_endpoint` | HA endpoint (VIP/LB) | required |
| `pod_network_cidr` | Pod CIDR | `10.244.0.0/16` |
| `service_cidr` | Service CIDR | `10.96.0.0/12` |
| `calico_ipv4pool_ipip_mode` | IPIP mode | `Always` |

## Vault Commands

```bash
# Encrypt
ansible-vault encrypt inventories/staging/group_vars/vault.yml --vault-password-file .vault_pass

# View
ansible-vault view inventories/staging/group_vars/vault.yml --vault-password-file .vault_pass

# Edit
ansible-vault edit inventories/staging/group_vars/vault.yml --vault-password-file .vault_pass
```

## Verification

```bash
# Inventory structure
ansible-inventory -i inventories/staging/hosts --graph

# Hosts mapping
ansible-playbook -i inventories/staging/hosts playbooks/kubernetes.yml --list-hosts

# Variable check
ansible-inventory -i inventories/staging/hosts --host k8s-master-1 --vault-password-file .vault_pass | grep -E "cni|calico|control_plane"

# After deploy
kubectl get nodes -o wide
kubectl get pods -A
kubectl get pods -n calico-system
```

## Tags

| Tag | Use |
|-----|-----|
| `control-plane` | Bootstrap control plane |
| `workers` | Join workers |
| `cni` | Install Calico |
| `addons` | metrics-server, ingress, cert-manager |
| `verify` | Health check |

## Troubleshooting

**Apt lock error**: Wait for unattended-upgrades or kill process:
```bash
ansible -i inventories/staging/hosts all -m shell -a "killall -9 apt apt-get dpkg unattended-upgrades" -e "ansible_ssh_pass=vagrant ansible_become_pass=vagrant" --vault-password-file .vault_pass
```

**SSH permission denied**: Ensure vault has `ansible_ssh_pass` and `ansible_become_pass`, or copy SSH keys first.