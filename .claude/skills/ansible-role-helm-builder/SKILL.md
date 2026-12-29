---
name: ansible-role-helm-builder
description: >-
  Build a production-ready Ansible role that deploys a Kubernetes application
  via Helm under roles/k8s/<app_name> plus playbooks/<app_name>.yml. Automatically
  invoke when asked to create a new Kubernetes/Helm role (e.g. ingress-nginx,
  cert-manager, argocd, longhorn, metrics-server), convert a Helm install into a
  reusable role, or refactor a k8s role to conform to repo conventions. Enforces
  DRY reuse of roles/base/helm, kubernetes.core modules only, FQCN, asserts,
  Jinja2 manifest templates, English comments, Galaxy README and ansible-lint.
---

# Ansible Role Helm Builder

Golden reference: `roles/k8s/metallb` and `playbooks/metallb.yml`. Read them first and mirror their structure, naming, comments, tags and lint style.

## 1. Directory Structure (Required)

```
roles/k8s/<app_name>/
├── README.md                    # Ansible Galaxy style, English
├── defaults/main.yml            # All vars prefixed <app_name>_
├── meta/main.yml                # galaxy_info + galaxy_tags, dependencies: []
├── tasks/
│   ├── main.yml                 # import_tasks: preflight (always) → install → configure → verify
│   ├── preflight.yml            # ansible.builtin.assert input validation
│   ├── install.yml              # include_role base/helm ONLY
│   ├── configure.yml            # k8s_info waits + kubernetes.core.k8s apply CR/manifests
│   └── verify.yml               # k8s_info + assert resources exist
└── templates/
    └── <resource>.yml.j2        # One Jinja2 template per K8s resource kind
playbooks/<app_name>.yml         # Orchestration only; hosts: localhost, connection: local
```

Rules:
- Create only necessary files. No extra docs/reports.
- Playbook contains no tasks; only `vars` (example defaults) and `roles: - role: k8s/<app_name>  # noqa: role-name[path]`.
- Only touch `roles/k8s/<app_name>/` and `playbooks/<app_name>.yml` unless told otherwise.
- Do NOT run `git commit` or `git push`.

## 2. DRY — Always Reuse `roles/base/helm`

Never write `kubernetes.core.helm` / `kubernetes.core.helm_repository` directly. `tasks/install.yml` MUST call:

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
  tags: [<app_name>_install]
```

### `roles/base/helm` interface (`helm_base_*`)

| Variable | Default in base role | Notes |
| :--- | :--- | :--- |
| `helm_base_release_name` | `""` | Required |
| `helm_base_namespace` | `"default"` | Required |
| `helm_base_create_namespace` | `true` | |
| `helm_base_state` | `"present"` | `present` install/upgrade, `absent` uninstall |
| `helm_base_repo_name` / `helm_base_repo_url` | `""` | Add repo; leave empty for OCI/local |
| `helm_base_repo_username` / `helm_base_repo_password` | `""` | Private repos (vault) |
| `helm_base_update_repo_cache` | `true` | |
| `helm_base_chart_ref` | `""` | Required when `state=present` (e.g. `repo/chart`) |
| `helm_base_chart_version` | `""` | **Pin version in production** |
| `helm_base_kubeconfig` | `$KUBECONFIG` | Empty falls back to env/default |
| `helm_base_context` | `""` | Optional kube context |
| `helm_base_values` | `{}` | Inline dict |
| `helm_base_values_files` | `[]` | Static values files |
| `helm_base_values_template` | `""` | Jinja2 values template |
| `helm_base_atomic` / `helm_base_wait` / `helm_base_wait_timeout` | `true` / `true` / `"10m0s"` | Rollback + wait |
| `helm_base_force` / `helm_base_cleanup_on_fail` / `helm_base_skip_crds` | `false` / `true` / `false` | |
| `helm_base_verify_pods` / `helm_base_verify_retries` / `helm_base_verify_delay` | `true` / `12` / `10` | Post-deploy pod check |

Define every `<app_name>_*` variable in `defaults/main.yml`: release name, namespace, chart repo name/URL, chart ref, pinned chart version, `metallb_values`-style `{}` values, `kubeconfig` (`{{ lookup('env', 'KUBECONFIG') | default('', true) }}`), `kube_context`, `atomic`, `wait`, `wait_timeout`, plus wait retries/delay and app-specific settings. Use the official chart repo URL (never placeholders like `https://github.io`).

## 3. Kubernetes Module Standards

- **Forbidden:** `ansible.builtin.command` / `ansible.builtin.shell` for `kubectl` or `helm`. If truly unavoidable, include `changed_when` and `failed_when` — and `creates`/`removes` where applicable.
- **Apply resources:** `kubernetes.core.k8s` with `state: present` and `template: "{{ role_path }}/templates/<resource>.yml.j2"`; loop over items with `vars:` mapping `item` to a named var (e.g. `<app_name>_resource: "{{ item }}"`).
- **Wait for readiness before CRs:** use `kubernetes.core.k8s_info` with `register`, `until`, `retries`, `delay` to wait for the controller Deployment (`status.availableReplicas >= 1` and equals `replicas`) and, if the chart has a webhook, its Endpoints `subsets | length > 0`. This prevents webhook timeout errors right after chart install.
- Pass kubeconfig/context to every module as: `kubeconfig: "{{ <app_name>_kubeconfig if <app_name>_kubeconfig | length > 0 else omit }}"` (same pattern for `context`).
- Do not `include_role base/firewall` for cluster addons unless the task requires node firewall changes.

## 4. Code Quality & Documentation

- **FQCN everywhere:** `ansible.builtin.*`, `kubernetes.core.*`, `community.general.*`.
- **Preflight asserts:** validate mandatory vars at role start (`enabled` not required in assert), types, non-empty lists, allowed enum values, pinned chart version, unique item names. Use `quiet: true` and `fail_msg`.
- **Variables:** prefix `<app_name>_`; include `<app_name>_enabled: true` switch; gate install/configure/verify on `when: <app_name>_enabled | bool`.
- **Templates:** all manifests in `templates/*.yml.j2`, valid YAML, comments in English. Render booleans via `{{ (val | default(true) | bool) | lower }}`.
- **Comments:** short, technical **English** comments in all YAML and `.j2` files explaining variables, task groups and wait conditions.
- **Tags:** every task tagged (`[<app_name>]`, `[<app_name>_preflight]`, `[<app_name>_install]`, `[<app_name>_configure]`, `[<app_name>_verify]`); `import_tasks: preflight.yml` tagged `always`.
- **meta/main.yml:** `galaxy_info` with `role_name: <app_name>`, author, description, MIT license, `min_ansible_version: "2.15"`, platforms, `galaxy_tags`; `dependencies: []` (base/helm is included in install.yml).
- **README.md (English, Galaxy style):** Overview, Requirements (control node + cluster), Role Variables table (variable / default / required / description), item schema if list-of-dicts, Dependencies, Example Playbook, What the role does, Verification commands, License.
- **YAML pitfalls:** do not start an assert expression with a flow list `[...] is ...`; assign via `set_fact` first. Multi-line `until` expressions may use `>-`.

## 5. Mandatory Verification

Run before finishing and fix every error/warning:

```bash
ansible-playbook --syntax-check playbooks/<app_name>.yml
ansible-lint roles/k8s/<app_name> playbooks/<app_name>.yml
```

Notes:
- If `ansible-playbook` is aliased to `docker exec -it`, call `/usr/bin/ansible-playbook`.
- If `ansible-lint` tries to reach Galaxy, add `--offline`.
- Nested role path triggers `role-name[path]`; suppress inline: `- role: k8s/<app_name>  # noqa: role-name[path]`.
- Render-test Jinja templates locally if possible and validate output YAML.

## 6. Token-Saving Templates

Reusable file skeletons live in `templates/` next to this skill. Copy and replace `<app_name>` / `<App>` / `<APP>` placeholders:

- `templates/defaults.main.yml`
- `templates/tasks.main.yml`
- `templates/tasks.preflight.yml`
- `templates/tasks.install.yml`
- `templates/tasks.configure.yml`
- `templates/tasks.verify.yml`
- `templates/meta.main.yml`
- `templates/playbook.yml`
- `templates/resource.yml.j2`

Do not read `roles/base/helm` or `roles/base/firewall` sources again; the interface above is authoritative. Read only the role you are modifying plus at most one sample file in `inventories/staging/group_vars/` if needed.
