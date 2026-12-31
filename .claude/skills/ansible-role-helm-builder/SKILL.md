---
name: ansible-role-helm-builder
description: >-
  Build or refactor a production-ready Kubernetes Helm Ansible role under
  roles/k8s/<app_name> and playbooks/k8s/<app_name>.yml. Enforces DRY reuse of
  roles/base/helm, kubernetes.core modules, FQCN, asserts, Jinja2 templates,
  English comments, Galaxy README, and ansible-lint.
---

# Ansible Role Helm Builder

## 1. Layout & File Rules
```text
roles/k8s/<app_name>/
├── README.md                  # Ansible Galaxy style, English
├── defaults/main.yml          # All vars prefixed <app_name>_
├── meta/main.yml              # galaxy_info, dependencies: []
├── tasks/
│   ├── main.yml               # import_tasks: preflight (always) -> install -> configure -> verify -> uninstall
│   ├── preflight.yml          # ansible.builtin.assert input validation
│   ├── install.yml            # stale-release check + include_role base/helm
│   ├── configure.yml          # k8s_info waits + kubernetes.core.k8s apply/prune CRs
│   ├── verify.yml             # k8s_info + assert resources/workloads exist
│   └── uninstall.yml          # helm_base absent + purge release secrets + delete CRDs/namespace
└── templates/<resource>.yml.j2
playbooks/k8s/<app_name>.yml   # hosts: localhost, connection: local; vars + role only (no tasks)
```
- Copy skeletons from `templates/` next to this skill (`defaults.main.yml`, `meta.main.yml`, `tasks.main.yml`, `tasks.preflight.yml`, `tasks.install.yml`, `tasks.configure.yml`, `tasks.verify.yml`, `tasks.uninstall.yml`, `playbook.yml`, `resource.yml.j2`) and replace `<app_name>` / `<App>` / `<APP>`.
- Copy `tasks.install.yml` verbatim (only replace `<app_name>` / `<App>`).
- Do NOT read `roles/base/helm`, `roles/base/firewall`, or other roles unless explicitly asked.
- Only touch `roles/k8s/<app_name>/` and `playbooks/k8s/<app_name>.yml`. Never run `git commit`/`push`.

## 2. DRY — Reuse `roles/base/helm`
Never call `kubernetes.core.helm` or `helm_repository` directly. `tasks/install.yml` MUST use:
```yaml
- name: Deploy <APP> Helm chart via helm_base
  ansible.builtin.include_role:
    name: "base/helm"
  vars:
    helm_base_release_name: "{{ <app_name>_release_name }}"
    helm_base_namespace: "{{ <app_name>_namespace }}"
    helm_base_create_namespace: true
    helm_base_state: "present"
    helm_base_repo_name: "{{ <app_name>_chart_repo_name }}"
    helm_base_repo_url: "{{ <app_name>_chart_repo_url }}"
    helm_base_chart_ref: "{{ <app_name>_chart_ref }}"
    helm_base_chart_version: "{{ <app_name>_chart_version }}"
    helm_base_kubeconfig: "{{ <app_name>_kubeconfig }}"
    helm_base_context: "{{ <app_name>_kube_context }}"
    helm_base_values: "{{ <app_name>_values }}"
    helm_base_atomic: "{{ <app_name>_atomic }}"
    helm_base_wait: "{{ <app_name>_wait }}"
    helm_base_wait_timeout: "{{ <app_name>_wait_timeout }}"
  tags: [install]
```
Extra `helm_base_*` vars: `repo_username`, `repo_password`, `update_repo_cache` (`true`), `values_files` (`[]`), `values_template` (`""`), `force` (`false`), `cleanup_on_fail` (`true`), `skip_crds` (`false`), `disable_hook` (`false`), `verify_pods` (`true`), `verify_retries` (`12`), `verify_delay` (`10`).
Define all `<app_name>_*` vars in `defaults/main.yml` with real official chart repo URLs.

## 3. Kubernetes & Ansible Rules
- **Modules & FQCN**: Use FQCN (`ansible.builtin.*`, `kubernetes.core.*`). Never use `command`/`shell` for `kubectl` or `helm`.
- **Auth passthrough**: Pass `kubeconfig: "{{ <app_name>_kubeconfig if <app_name>_kubeconfig | length > 0 else omit }}"` (same for `context`) to every `kubernetes.core` task.
- **Preflight**: Validate mandatory vars, `state in ['present', 'absent']`, types (`is sequence and is not string`), enums, pinned version, unique item names (`quiet: true`, `fail_msg`). Do not start `assert` expressions with `[...]` flow lists (use `set_fact` first).
- **Gating & Tags**: Role tag `[<app_name>]` on `main.yml` imports; `preflight` tagged `[<app_name>, preflight, always]`. Gate `install/configure/verify` on `[<app_name>_enabled | bool, <app_name>_state == 'present']`; gate `uninstall` on `[<app_name>_enabled | bool, <app_name>_state == 'absent' or 'uninstall' in ansible_run_tags]`.
- **Charts with vs. without CRs**:
  - *With CRs*: Wait via `k8s_info` (`until`/`retries`/`delay`) for controller workload readiness (`availableReplicas`/`readyReplicas`/`numberReady`) and webhook `Endpoints` (`subsets | length > 0`), gated on `<app_name>_resources | length > 0`. Match CRD required fields/enums; render strings/collections with `| to_json` and booleans with `| bool | lower`. Omit `namespace` for cluster-scoped CRs.
  - *Without CRs*: Omit `<app_name>_resources`, `templates/*.yml.j2`, and CR apply/prune tasks; have `verify.yml` assert main controller Deployment/StatefulSet/DaemonSet readiness instead.
- **Convergence**: Label managed resources `app.kubernetes.io/managed-by: ansible`; prune unlisted names via `k8s_info` + `difference(...)`. Always use `| default([])` / `| default({})` on registered outputs; omit `is defined` for `defaults/main.yml` vars.
- **Uninstall order**: `helm_base` (`state: absent`, `disable_hook: "{{ <app_name>_uninstall_disable_hook }}"`) -> purge Helm release secrets -> delete chart CRDs by API group suffix (`\.<crd_api_group>$`) -> delete namespace. Never delete PVCs/node data.
- **Docs & Hygiene**: Short English comments in YAML/Jinja2; Galaxy-style English `README.md` (vars table, tags, playbook example, uninstall, verification); trailing newline on all files; no `base/firewall` unless node firewall changes are needed.

## 4. Verification
Run once after writing all files and fix any lint/syntax issues:
```bash
/usr/bin/ansible-playbook --syntax-check playbooks/k8s/<app_name>.yml && ansible-lint --offline roles/k8s/<app_name> playbooks/k8s/<app_name>.yml
```