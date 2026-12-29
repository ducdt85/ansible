.
├── ansible.cfg
├── ansible-docker.sh
├── CLAUDE.md
├── DAILY.md
├── Dockerfile
├── docs
│   ├── ANSIBLE_AUDIT.md
│   ├── CROSS_PLATFORM_COMPATIBILITY.md
│   ├── REFACTORING_REPORT.md
│   └── TESTING_REPORT.md
├── group_vars
│   ├── all.yml
│   ├── production.yml
│   ├── staging.yml
│   └── vault.example.yml
├── inventories
│   ├── production
│   │   ├── group_vars
│   │   │   ├── k8s_cluster.yml
│   │   │   └── vault.yml
│   │   └── hosts
│   └── staging
│       ├── group_vars
│       │   ├── all.yml
│       │   ├── databases.yml
│       │   ├── k8s_cluster.yml
│       │   ├── kafka.yml
│       │   ├── loadbalancers.yml
│       │   ├── minio_cluster.yml
│       │   ├── rabbitmq.yml
│       │   ├── redis_sentinel.yml
│       │   └── vault.yml
│       ├── hosts
│       └── host_vars
│           ├── kafka-01.yml
│           ├── kafka-02.yml
│           ├── kafka-03.yml
│           ├── minio-01.yml
│           ├── minio-02.yml
│           ├── rabbitmq-01.yml
│           ├── rabbitmq-02.yml
│           ├── rabbitmq-03.yml
│           ├── redis-01.yml
│           ├── redis-02.yml
│           └── redis-03.yml
├── Note.md
├── playbooks
│   ├── apps
│   │   └── webserver.yml
│   ├── configure-db.yml
│   ├── infra
│   │   ├── kafka.yml
│   │   ├── keepalived.yml
│   │   ├── minio.yml
│   │   ├── rabbitmq.yml
│   │   └── redis_sentinel.yml
│   ├── k8s_deploy_by_helm.yml
│   ├── k8s_metallb.yml
│   ├── k8s_promtheus.yml
│   ├── kubernetes_etcd_backup.yml
│   ├── kubernetes_reset.yml
│   ├── kubernetes_restore_etcd.yml
│   ├── kubernetes_setup.yml
│   ├── kubernetes_upgrade.yml
│   └── site.yml
├── PROXY_AI.md
├── README.md
├── requirements.yml
├── roles
│   ├── apps
│   │   └── webserver
│   │       ├── defaults
│   │       │   └── main.yml
│   │       ├── handlers
│   │       │   └── main.yml
│   │       ├── meta
│   │       │   └── main.yml
│   │       ├── README.md
│   │       ├── tasks
│   │       │   ├── configure.yml
│   │       │   ├── install.yml
│   │       │   ├── loadbalancer.yml
│   │       │   └── main.yml
│   │       ├── templates
│   │       │   ├── 10-web-app.cfg.j2
│   │       │   ├── app
│   │       │   │   └── env.j2
│   │       │   ├── index.html.j2
│   │       │   ├── logrotate
│   │       │   │   ├── app.j2
│   │       │   │   ├── nginx.j2
│   │       │   │   └── php-fpm.j2
│   │       │   ├── nginx
│   │       │   │   ├── nginx.conf.j2
│   │       │   │   ├── rate-limit.conf.j2
│   │       │   │   ├── security-headers.conf.j2
│   │       │   │   └── site.conf.j2
│   │       │   ├── nginx-site.conf.j2
│   │       │   └── php-fpm
│   │       │       ├── opcache.ini.j2
│   │       │       ├── php-fpm.conf.j2
│   │       │       ├── php.ini.j2
│   │       │       └── www.conf.j2
│   │       └── vars
│   │           └── main.yml
│   ├── base
│   │   ├── common
│   │   │   ├── defaults
│   │   │   │   └── main.yml
│   │   │   ├── handlers
│   │   │   │   └── main.yml
│   │   │   ├── meta
│   │   │   │   └── main.yml
│   │   │   ├── README.md
│   │   │   ├── tasks
│   │   │   │   ├── Archlinux.yml
│   │   │   │   ├── Debian.yml
│   │   │   │   ├── deploy_user.yml
│   │   │   │   ├── fail2ban.yml
│   │   │   │   ├── firewall_firewalld.yml
│   │   │   │   ├── firewall_nftables.yml
│   │   │   │   ├── firewall_ufw.yml
│   │   │   │   ├── firewall.yml
│   │   │   │   ├── logrotate.yml
│   │   │   │   ├── main.yml
│   │   │   │   ├── ntp.yml
│   │   │   │   ├── RedHat.yml
│   │   │   │   ├── ssh.yml
│   │   │   │   ├── Suse.yml
│   │   │   │   ├── sysctl.yml
│   │   │   │   └── ufw.yml
│   │   │   ├── templates
│   │   │   │   ├── chrony.conf.j2
│   │   │   │   ├── fail2ban
│   │   │   │   │   └── jail.local.j2
│   │   │   │   ├── logrotate.conf.j2
│   │   │   │   ├── nftables.conf.j2
│   │   │   │   └── sshd_config.j2
│   │   │   └── vars
│   │   │       └── main.yml
│   │   ├── firewall
│   │   │   ├── defaults
│   │   │   │   └── main.yml
│   │   │   ├── handlers
│   │   │   │   └── main.yml
│   │   │   ├── meta
│   │   │   │   └── main.yml
│   │   │   ├── README.md
│   │   │   └── tasks
│   │   │       ├── debian.yml
│   │   │       ├── main.yml
│   │   │       └── redhat.yml
│   │   └── pkg_install
│   │       ├── defaults
│   │       │   └── main.yml
│   │       └── tasks
│   │           ├── Debian.yml
│   │           ├── main.yml
│   │           └── Redhat.yml
│   ├── database
│   │   ├── defaults
│   │   │   └── main.yml
│   │   ├── handlers
│   │   │   └── main.yml
│   │   ├── meta
│   │   │   └── main.yml
│   │   ├── README.md
│   │   ├── tasks
│   │   │   ├── Archlinux.yml
│   │   │   ├── Debian.yml
│   │   │   ├── main.yml
│   │   │   ├── mysql.yml
│   │   │   ├── postgresql.yml
│   │   │   ├── RedHat.yml
│   │   │   ├── replication.yml
│   │   │   ├── setup.yml
│   │   │   └── Suse.yml
│   │   ├── templates
│   │   │   ├── mysql
│   │   │   │   ├── mysqld.cnf.j2
│   │   │   │   └── replication.cnf.j2
│   │   │   └── postgresql
│   │   │       ├── pg_hba.conf.j2
│   │   │       ├── postgresql.conf.j2
│   │   │       └── recovery.conf.j2
│   │   └── vars
│   │       └── main.yml
│   ├── helm_base
│   │   ├── defaults
│   │   │   └── main.yml
│   │   ├── handlers
│   │   │   └── main.yml
│   │   ├── meta
│   │   │   └── main.yml
│   │   ├── README.md
│   │   ├── tasks
│   │   │   ├── absent.yml
│   │   │   ├── assert.yml
│   │   │   ├── deploy.yml
│   │   │   └── main.yml
│   │   └── vars
│   │       └── main.yml
│   ├── infra
│   │   ├── haproxy
│   │   │   ├── defaults
│   │   │   │   └── main.yml
│   │   │   ├── handlers
│   │   │   │   └── main.yml
│   │   │   ├── meta
│   │   │   │   └── main.yml
│   │   │   ├── README.md
│   │   │   ├── tasks
│   │   │   │   ├── configure.yml
│   │   │   │   ├── install.yml
│   │   │   │   └── main.yml
│   │   │   └── templates
│   │   │       ├── haproxy.cfg.j2
│   │   │       └── override.conf.j2
│   │   ├── keepalived
│   │   │   ├── defaults
│   │   │   │   └── main.yml
│   │   │   ├── handlers
│   │   │   │   └── main.yml
│   │   │   ├── meta
│   │   │   │   └── main.yml
│   │   │   ├── README.md
│   │   │   ├── tasks
│   │   │   │   ├── configure.yml
│   │   │   │   ├── install.yml
│   │   │   │   └── main.yml
│   │   │   └── templates
│   │   │       └── keepalived.cfg.j2
│   │   └── minio
│   │       ├── defaults
│   │       │   └── main.yml
│   │       ├── handlers
│   │       │   └── main.yml
│   │       ├── meta
│   │       │   └── main.yml
│   │       ├── README.md
│   │       ├── tasks
│   │       │   ├── configure.yml
│   │       │   ├── firewall.yml
│   │       │   ├── install.yml
│   │       │   ├── main.yml
│   │       │   └── storage.yml
│   │       └── templates
│   │           ├── haproxy_minio.cfg.j2
│   │           ├── minio.env.j2
│   │           └── minio.service.j2
│   ├── k8s_metallb
│   │   ├── defaults
│   │   │   └── main.yml
│   │   ├── handlers
│   │   │   └── main.yml
│   │   ├── meta
│   │   │   └── main.yml
│   │   ├── README.md
│   │   ├── tasks
│   │   │   └── main.yml
│   │   └── vars
│   │       └── main.yml
│   ├── kafka
│   │   ├── defaults
│   │   │   └── main.yml
│   │   ├── handlers
│   │   │   └── main.yml
│   │   ├── meta
│   │   │   └── main.yml
│   │   ├── tasks
│   │   │   ├── cluster_id.yml
│   │   │   ├── configure.yml
│   │   │   ├── install.yml
│   │   │   ├── main.yml
│   │   │   ├── preflight.yml
│   │   │   ├── service.yml
│   │   │   ├── storage.yml
│   │   │   ├── sysctl.yml
│   │   │   └── verify.yml
│   │   └── templates
│   │       ├── kafka.service.j2
│   │       └── server.properties.j2
│   ├── kube_prometheus_stack
│   │   ├── defaults
│   │   │   └── main.yml
│   │   ├── meta
│   │   │   └── main.yml
│   │   ├── tasks
│   │   │   ├── install.yml
│   │   │   └── main.yml
│   │   ├── templates
│   │   │   └── values.yaml.j2
│   │   └── vars
│   │       └── main.yml
│   ├── kubernetes
│   │   ├── defaults
│   │   │   └── main.yml
│   │   ├── handlers
│   │   │   └── main.yml
│   │   ├── meta
│   │   │   └── main.yml
│   │   ├── README.md
│   │   ├── STRUCTURE.md
│   │   ├── tasks
│   │   │   ├── addons
│   │   │   │   ├── cert_manager.yml
│   │   │   │   ├── etcd_backup.yml
│   │   │   │   ├── longhorn.yml
│   │   │   │   ├── main.yml
│   │   │   │   ├── metallb.yml
│   │   │   │   ├── metrics_server.yml
│   │   │   │   └── nginx_ingress.yml
│   │   │   ├── common
│   │   │   │   ├── containerd.yml
│   │   │   │   ├── kubernetes.yml
│   │   │   │   ├── main.yml
│   │   │   │   ├── os_debian.yml
│   │   │   │   ├── os_redhat.yml
│   │   │   │   └── system.yml
│   │   │   ├── control_plane
│   │   │   │   ├── cni.yml
│   │   │   │   ├── init.yml
│   │   │   │   ├── join.yml
│   │   │   │   ├── kubeconfig.yml
│   │   │   │   └── main.yml
│   │   │   ├── loadbalancer
│   │   │   │   ├── configure.yml
│   │   │   │   ├── install.yml
│   │   │   │   ├── main.yml
│   │   │   │   └── service.yml
│   │   │   ├── main.yml
│   │   │   ├── preflight.yml
│   │   │   ├── verify.yml
│   │   │   └── worker
│   │   │       ├── join.yml
│   │   │       └── main.yml
│   │   └── templates
│   │       ├── etcd-backup-cronjob.yaml.j2
│   │       ├── k8s-api-haproxy.cfg.j2
│   │       ├── k8s-api-keepalived.conf.j2
│   │       └── k8s-api-lb-healthcheck.sh.j2
│   ├── loadbalancer
│   │   ├── defaults
│   │   │   └── main.yml
│   │   ├── handlers
│   │   │   └── main.yml
│   │   ├── meta
│   │   │   └── main.yml
│   │   ├── README.md
│   │   ├── tasks
│   │   │   ├── haproxy_configure.yml
│   │   │   ├── main.yml
│   │   │   └── nginx_configure.yml
│   │   ├── templates
│   │   │   ├── haproxy_lb.cfg.j2
│   │   │   └── nginx_lb.conf.j2
│   │   └── vars
│   │       └── main.yml
│   ├── monitoring
│   │   ├── defaults
│   │   │   └── main.yml
│   │   ├── meta
│   │   │   └── main.yml
│   │   ├── README.md
│   │   ├── tasks
│   │   │   ├── alertmanager.yml
│   │   │   ├── docker.yml
│   │   │   ├── grafana.yml
│   │   │   ├── main.yml
│   │   │   ├── node-exporter.yml
│   │   │   └── prometheus.yml
│   │   ├── templates
│   │   │   ├── alertmanager
│   │   │   │   ├── alertmanager.yml.j2
│   │   │   │   └── docker-compose.yml.j2
│   │   │   ├── grafana
│   │   │   │   ├── dashboards.yml.j2
│   │   │   │   ├── datasources.yml.j2
│   │   │   │   └── docker-compose.yml.j2
│   │   │   ├── node-exporter
│   │   │   │   └── node_exporter.service.j2
│   │   │   └── prometheus
│   │   │       ├── alerts.yml.j2
│   │   │       ├── docker-compose.yml.j2
│   │   │       └── prometheus.yml.j2
│   │   └── vars
│   │       └── main.yml
│   ├── rabbitmq
│   │   ├── defaults
│   │   │   └── main.yml
│   │   ├── handlers
│   │   │   └── main.yml
│   │   ├── meta
│   │   │   └── main.yml
│   │   ├── tasks
│   │   │   ├── admin_setup.yml
│   │   │   ├── cluster_setup.yml
│   │   │   ├── cluster.yml
│   │   │   ├── configure.yml
│   │   │   ├── install.yml
│   │   │   ├── main.yml
│   │   │   ├── preflight.yml
│   │   │   ├── service.yml
│   │   │   └── verify.yml
│   │   └── templates
│   │       ├── advanced.config.j2
│   │       ├── rabbitmq-cluster.conf.j2
│   │       └── rabbitmq.conf.j2
│   └── redis_sentinel
│       ├── defaults
│       │   └── main.yml
│       ├── handlers
│       │   └── main.yml
│       ├── meta
│       │   └── main.yml
│       ├── tasks
│       │   ├── configure_sentinel.yml
│       │   ├── configure.yml
│       │   ├── main.yml
│       │   ├── service_sentinel.yml
│       │   ├── service.yml
│       │   ├── sysctl.yml
│       │   ├── verify_sentinel.yml
│       │   └── verify.yml
│       └── templates
│           ├── redis.conf.j2
│           └── sentinel.conf.j2
├── STRUCTURE.md
├── Upgrade.md
├── vault.yml
└── vault.yml.disabled

134 directories, 298 files
