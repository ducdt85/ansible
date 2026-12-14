# Monitoring Role

Deploys **Prometheus + Grafana + Node Exporter + Alertmanager** stack via Docker Compose.

## What it does

- Runs Prometheus for metrics collection
- Runs Grafana for dashboards (pre-configured datasources & dashboards)
- Deploys Node Exporter on each host for system metrics
- Configures Alertmanager for alert routing

## Run standalone

```bash
ansible-playbook -i inventories/production/hosts playbooks/monitoring.yml
```

## Access

- Grafana: `http://<host>:3000` (admin / `grafana_admin_password` from vault)
- Prometheus: `http://<host>:9090`
- Alertmanager: `http://<host>:9093`

## Variables

See `defaults/main.yml` — key vars: `monitoring_stack_enabled`, `grafana_admin_password`, `retention_days`.