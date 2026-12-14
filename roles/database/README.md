# Database Role

Deploys **PostgreSQL** and/or **MySQL** with replication support.

## What it does

- Installs database server (distro-specific)
- Configures instance, auth, and networking
- Sets up replication (primary/replica)
- Manages databases, users, and grants
- Configures backups via cron

## Run standalone

```bash
# PostgreSQL only
ansible-playbook -i inventories/production/hosts playbooks/database.yml -e "db_engine=postgresql"

# MySQL only
ansible-playbook -i inventories/production/hosts playbooks/database.yml -e "db_engine=mysql"
```

## Variables

See `defaults/main.yml` — key vars: `db_engine`, `databases`, `db_users`, `replication_enabled`.