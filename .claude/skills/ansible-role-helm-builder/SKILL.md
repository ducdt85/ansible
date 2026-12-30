---
name: ansible-role-helm-builder
description: >-
  Build a production-ready Ansible role that deploys a Kubernetes application
  via Helm under roles/k8s/<app_name> plus playbooks/k8s/<app_name>.yml. Automatically
  invoke when asked to create a new Kubernetes/Helm role (e.g. ingress-nginx,
  cert-manager, argocd, longhorn, metrics-server), convert a Helm install into a
  reusable role, or refactor a k8s role to conform to repo conventions. Enforces
  DRY reuse of roles/base/helm, kubernetes.core modules only, FQCN, asserts,
  Jinja2 manifest templates, English comments, Galaxy README and ansible-lint.
---

# Ansible Role Helm Builder

Golden reference: `roles/k8s/metallb` and `playbooks/k8s/metallb.yml`. Read them first and mirror their structure, naming, comments and lint style (this skill's rules below take precedence where they differ, e.g. tags/state/uninstall).

## 1. Directory Structure (Required)

```
roles/k8s/<app_name>/
├── README.md                    # Ansible Galaxy style, English
├── defaults/main.yml            # All vars prefixed <app_name>_
├── meta/main.yml                # galaxy_info + galaxy_tags, dependencies: []
├── tasks/
│   ├── main.yml                 # import_tasks: preflight (always) → install → configure → verify → uninstall
│   ├── preflight.yml            # ansible.builtin.assert input validation
│   ├── install.yml              # stale-release check + include_role base/helm
│   ├── configure.yml            # k8s_info waits + kubernetes.core.k8s apply/prune CRs
│   ├── verify.yml               # k8s_info + assert resources exist
│   └── uninstall.yml            # helm_base absent + purge release secrets + delete CRDs/namespace
└── templates/
    └── <resource>.yml.j2        # One Jinja2 template per K8s resource kind
playbooks/k8s/<app_name>.yml     # Orchestration only; hosts: localhost, connection: local
```

Rules:
- Create only necessary files. No extra docs/reports.
- Playbook contains no tasks; only `vars` (example defaults) and `roles: - role: k8s/<app_name>  # noqa: role-name[path]`.
- Only touch `roles/k8s/<app_name>/` and `playbooks/k8s/<app_name>.yml` unless told otherwise.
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
  tags: [install]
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
| `helm_base_disable_hook` | `false` | Skip chart hooks (e.g. failing pre-delete hook Jobs) on uninstall; set `true` from uninstall.yml when the role deletes CRDs/namespace itself |
| `helm_base_verify_pods` / `helm_base_verify_retries` / `helm_base_verify_delay` | `true` / `12` / `10` | Post-deploy pod check |

Define every `<app_name>_*` variable in `defaults/main.yml`: `enabled`, `state` (`present`/`absent`), uninstall flags (`uninstall_delete_crds`, `uninstall_delete_namespace`, `uninstall_disable_hook`), release name, namespace, chart repo name/URL, chart ref, pinned chart version, `metallb_values`-style `{}` values, `kubeconfig` (`{{ lookup('env', 'KUBECONFIG') | default('', true) }}`), `kube_context`, `atomic`, `wait`, `wait_timeout`, plus wait retries/delay and app-specific settings. Use the official chart repo URL (never placeholders like `https://github.io`).

## 3. Kubernetes Module Standards

- **Forbidden:** `ansible.builtin.command` / `ansible.builtin.shell` for `kubectl` or `helm`. If truly unavoidable, include `changed_when` and `failed_when` — and `creates`/`removes` where applicable.
- **Apply resources:** `kubernetes.core.k8s` with `state: present` and `template: "{{ role_path }}/templates/<resource>.yml.j2"`; loop over items with `vars:` mapping `item` to a named var (e.g. `<app_name>_resource: "{{ item }}"`).
- **CRD/webhook schema:** before writing a CR template, inspect the chart's CRD / `kubectl explain <kind>.spec` for required identity fields, enums and types (admission webhooks reject objects with missing fields or nil maps). Render every map/list field with defaults (`{{ (val | default([])) | to_json }}` / `default({})`) instead of conditionally omitting it; keep fields like `spec.name` in sync with `metadata.name` when the webhook validates them.
- **Readiness waits before CRs:** use `kubernetes.core.k8s_info` + `register`, `until`, `retries`, `delay`. Wait for the actual controller workload kind (Deployment `availableReplicas`, StatefulSet `readyReplicas`, DaemonSet `numberReady == desiredNumberScheduled`) and, if the chart ships a webhook, its Endpoints `subsets | length > 0`. Gate all waits with `when: <app_name>_resources | length > 0` so runs without CR items (and reruns) stay fast.
- **Idempotency & convergence:** label all managed resources `app.kubernetes.io/managed-by: ansible`. After applying, list managed resources via `k8s_info` with `label_selectors` and delete names not in the desired list (`| difference(...)`) so removed items are pruned. Use `default([])`/`default({})` on every registered `resources` access; do not add `is defined` checks for variables declared in `defaults/main.yml`.
- **Helm stale releases:** `kubernetes.core.helm` skips uninstall when a release status starts with `uninstalling`, and `helm upgrade -i` fails with `"has no deployed releases"` for `failed`/`uninstalling` releases. Before install, read Secrets `owner=helm,name=<release>` in the namespace, determine the latest `version` label's `status`, and `assert` it is not in `['failed', 'uninstalling']` with an actionable `-t uninstall` message. After uninstall, delete any leftover release secrets so the next install starts clean.
- **Uninstall order** (`tasks/uninstall.yml`): `helm_base` with `helm_base_state: absent` and `helm_base_disable_hook: "{{ <app_name>_uninstall_disable_hook }}"` → purge leftover Helm release secrets → delete chart CRDs (clears CRs stuck on finalizers) → delete namespace. Never delete PVCs/node data; document that they remain.
- Pass kubeconfig/context to every module as: `kubeconfig: "{{ <app_name>_kubeconfig if <app_name>_kubeconfig | length > 0 else omit }}"` (same pattern for `context`).
- Do not `include_role base/firewall` for cluster addons unless the task requires node firewall changes.

## 4. Code Quality & Documentation

- **FQCN everywhere:** `ansible.builtin.*`, `kubernetes.core.*`, `community.general.*`.
- **Preflight asserts:** validate mandatory vars at role start (`enabled` not required in assert), `<app_name>_state in ['present', 'absent']`, types, non-empty lists, allowed enum values, pinned chart version, unique item names, and app-specific formats (check `item.field is string` before `.split()` etc.; allow standard descriptors for cron). Use `quiet: true` and `fail_msg`.
- **Variables:** prefix `<app_name>_`; include `<app_name>_enabled: true` and `<app_name>_state: "present"`; gate install/configure/verify on `when: [<app_name>_enabled | bool, <app_name>_state == 'present']`; gate uninstall on `when: [<app_name>_enabled | bool, <app_name>_state == 'absent' or 'uninstall' in ansible_run_tags]` so `-t uninstall` works standalone.
- **Templates:** all manifests in `templates/*.yml.j2`, valid YAML (trailing newline), comments in English. Render all strings/collections with `| to_json` (safe quoting/escaping, stable output across reruns); render booleans via `{{ (val | default(true) | bool) | lower }}`. Prefer `to_json` over hand-written `{% for %}` loops for maps/lists.
- **Comments:** short, technical **English** comments in all YAML and `.j2` files explaining variables, task groups and wait conditions.
- **Tags:** use short task tags `[preflight]`, `[install]`, `[configure]`, `[verify]`, `[uninstall]` (plus optional resource-only subtag, e.g. `[configure, backups]`); role-level tag `[<app_name>]` is added on `main.yml` imports; `import_tasks: preflight.yml` tagged `[<app_name>, preflight, always]`. Document tags in README.
- **meta/main.yml:** `galaxy_info` with `role_name: <app_name>`, author, description, MIT license, `min_ansible_version: "2.15"`, platforms, `galaxy_tags`; `dependencies: []` (base/helm is included in install.yml).
- **README.md (English, Galaxy style):** Overview, Requirements (control node + cluster), Role Variables table (including `state` and `uninstall_*` vars), item schema if list-of-dicts (all optional fields), Tags, Dependencies, Example Playbook (correct path `playbooks/k8s/<app_name>.yml`), Uninstall usage, What the role does (including uninstall), Verification commands, License.
- **YAML pitfalls:** do not start an assert expression with a flow list `[...] is ...`; assign via `set_fact` first. Multi-line `until` expressions may use `>-`. When bulk-renaming tags avoid touching `<app_name>_` variable names with the same prefix.
- **Verification hygiene:** every file ends with a newline; `verify.yml` uses `default([])` on `resources` before `map`/`set_fact` so assertions stay safe when lists are empty.

## 5. Mandatory Verification

Run before finishing and fix every error/warning:

```bash
ansible-playbook --syntax-check playbooks/k8s/<app_name>.yml
ansible-lint roles/k8s/<app_name> playbooks/k8s/<app_name>.yml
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
- `templates/tasks.uninstall.yml`
- `templates/meta.main.yml`
- `templates/playbook.yml`
- `templates/resource.yml.j2`

Do not read `roles/base/helm` or `roles/base/firewall` sources again; the interface above is authoritative. Read only the role you are modifying plus at most one sample file in `inventories/staging/group_vars/` if needed.
