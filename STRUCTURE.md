.
├── ansible.cfg
├── ansible-docker.sh
├── CLAUDE.md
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
│       │   ├── loadbalancers.yml
│       │   ├── minio_cluster.yml
│       │   └── vault.yml
│       ├── hosts
│       └── host_vars
│           ├── minio-01.yml
│           └── minio-02.yml
├── playbooks
│   ├── configure-db.yml
│   ├── deploy-web.yml
│   ├── k8s_deploy_by_helm.yml
│   ├── k8s_metallb.yml
│   ├── k8s_promtheus.yml
│   ├── keepalived.yml
│   ├── kubernetes_etcd_backup.yml
│   ├── kubernetes_reset.yml
│   ├── kubernetes_restore_etcd.yml
│   ├── kubernetes_setup.yml
│   ├── kubernetes_upgrade.yml
│   ├── loadbalancer.yml
│   ├── minio.yml
│   └── site.yml
├── README.md
├── requirements.yml
├── roles
│   ├── common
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
│   │   │   ├── deploy_user.yml
│   │   │   ├── fail2ban.yml
│   │   │   ├── firewall_firewalld.yml
│   │   │   ├── firewall_nftables.yml
│   │   │   ├── firewall_ufw.yml
│   │   │   ├── firewall.yml
│   │   │   ├── logrotate.yml
│   │   │   ├── main.yml
│   │   │   ├── ntp.yml
│   │   │   ├── RedHat.yml
│   │   │   ├── ssh.yml
│   │   │   ├── Suse.yml
│   │   │   ├── sysctl.yml
│   │   │   └── ufw.yml
│   │   ├── templates
│   │   │   ├── chrony.conf.j2
│   │   │   ├── fail2ban
│   │   │   │   └── jail.local.j2
│   │   │   ├── logrotate.conf.j2
│   │   │   ├── nftables.conf.j2
│   │   │   └── sshd_config.j2
│   │   └── vars
│   │       └── main.yml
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
│   ├── firewall_base
│   │   ├── defaults
│   │   │   └── main.yml
│   │   ├── handlers
│   │   │   └── main.yml
│   │   ├── meta
│   │   │   └── main.yml
│   │   ├── README.md
│   │   ├── tasks
│   │   │   ├── debian.yml
│   │   │   ├── main.yml
│   │   │   └── redhat.yml
│   │   └── templates
│   │       ├── minio.env.j2
│   │       └── minio.service.j2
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
│   ├── keepalived
│   │   ├── defaults
│   │   │   └── main.yml
│   │   ├── handlers
│   │   │   └── main.yml
│   │   ├── meta
│   │   │   └── main.yml
│   │   ├── README.md
│   │   ├── tasks
│   │   │   ├── configure.yml
│   │   │   └── main.yml
│   │   └── templates
│   │       └── keepalived.cfg.j2
│   ├── kubernetes
│   │   ├── defaults
│   │   │   └── main.yml
│   │   ├── handlers
│   │   │   └── main.yml
│   │   ├── meta
│   │   │   └── main.yml
│   │   ├── README.md
│   │   ├── STRUCTURE.md
│   │   └── tasks
│   │       ├── addons
│   │       │   ├── cert_manager.yml
│   │       │   ├── etcd_backup.yml
│   │       │   ├── longhorn.yml
│   │       │   ├── main.yml
│   │       │   ├── metallb.yml
│   │       │   ├── metrics_server.yml
│   │       │   └── nginx_ingress.yml
│   │       ├── common
│   │       │   ├── containerd.yml
│   │       │   ├── kubernetes.yml
│   │       │   ├── main.yml
│   │       │   ├── os_debian.yml
│   │       │   ├── os_redhat.yml
│   │       │   └── system.yml
│   │       ├── control_plane
│   │       │   ├── cni.yml
│   │       │   ├── init.yml
│   │       │   ├── join.yml
│   │       │   ├── kubeconfig.yml
│   │       │   └── main.yml
│   │       ├── main.yml
│   │       ├── verify.yml
│   │       └── worker
│   │           ├── join.yml
│   │           └── main.yml
│   ├── kubernetes_bk
│   │   ├── addons
│   │   │   ├── cert_manager
│   │   │   │   ├── meta
│   │   │   │   │   └── main.yml
│   │   │   │   └── tasks
│   │   │   │       └── main.yml
│   │   │   ├── longhorn
│   │   │   │   ├── meta
│   │   │   │   │   └── main.yml
│   │   │   │   └── tasks
│   │   │   │       └── main.yml
│   │   │   ├── metallb
│   │   │   │   ├── meta
│   │   │   │   │   └── main.yml
│   │   │   │   └── tasks
│   │   │   │       └── main.yml
│   │   │   ├── metrics_server
│   │   │   │   ├── meta
│   │   │   │   │   └── main.yml
│   │   │   │   └── tasks
│   │   │   │       └── main.yml
│   │   │   └── nginx_ingress
│   │   │       ├── meta
│   │   │       │   └── main.yml
│   │   │       └── tasks
│   │   │           └── main.yml
│   │   ├── common
│   │   │   ├── defaults
│   │   │   │   └── main.yml
│   │   │   ├── handlers
│   │   │   │   └── main.yml
│   │   │   ├── meta
│   │   │   │   └── main.yml
│   │   │   └── tasks
│   │   │       ├── Archlinux.yml
│   │   │       ├── containerd.yml
│   │   │       ├── Debian.yml
│   │   │       ├── firewall.yml
│   │   │       ├── kubelet.yml
│   │   │       ├── packages.yml
│   │   │       ├── RedHat.yml
│   │   │       ├── setup.yml
│   │   │       ├── Suse.yml
│   │   │       └── sysctl.yml
│   │   ├── control_plane
│   │   │   ├── meta
│   │   │   │   └── main.yml
│   │   │   └── tasks
│   │   │       ├── cni
│   │   │       │   ├── calico.yml
│   │   │       │   ├── cilium.yml
│   │   │       │   ├── deploy.yml
│   │   │       │   └── flannel.yml
│   │   │       ├── init.yml
│   │   │       ├── join_token.yml
│   │   │       ├── join.yml
│   │   │       ├── kubeconfig.yml
│   │   │       ├── labels_taints.yml
│   │   │       ├── main.yml
│   │   │       └── upload_config.yml
│   │   ├── install
│   │   │   ├── meta
│   │   │   │   └── main.yml
│   │   │   └── tasks
│   │   │       ├── containerd.yml
│   │   │       ├── firewall.yml
│   │   │       ├── kubelet.yml
│   │   │       ├── main.yml
│   │   │       ├── packages.yml
│   │   │       ├── setup.yml
│   │   │       └── sysctl.yml
│   │   ├── prerequisites
│   │   │   ├── meta
│   │   │   │   └── main.yml
│   │   │   └── tasks
│   │   │       ├── containerd.yml
│   │   │       ├── firewall.yml
│   │   │       ├── kubelet.yml
│   │   │       ├── main.yml
│   │   │       ├── packages.yml
│   │   │       ├── setup.yml
│   │   │       └── sysctl.yml
│   │   ├── README.md
│   │   ├── verify
│   │   │   ├── meta
│   │   │   │   └── main.yml
│   │   │   ├── README.md
│   │   │   └── tasks
│   │   │       └── main.yml
│   │   └── worker
│   │       ├── meta
│   │       │   └── main.yml
│   │       └── tasks
│   │           ├── join.yml
│   │           ├── labels_taints.yml
│   │           └── main.yml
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
│   ├── minio
│   │   ├── defaults
│   │   │   └── main.yml
│   │   ├── handlers
│   │   │   └── main.yml
│   │   ├── meta
│   │   │   └── main.yml
│   │   ├── README.md
│   │   ├── tasks
│   │   │   ├── configure.yml
│   │   │   ├── firewall.yml
│   │   │   ├── main.yml
│   │   │   └── storage.yml
│   │   └── templates
│   │       ├── minio.env.j2
│   │       └── minio.service.j2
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
│   ├── pkg_install
│   │   ├── defaults
│   │   │   └── main.yml
│   │   └── tasks
│   │       ├── Debian.yml
│   │       ├── main.yml
│   │       └── Redhat.yml
│   └── webserver
│       ├── defaults
│       │   └── main.yml
│       ├── handlers
│       │   └── main.yml
│       ├── meta
│       │   └── main.yml
│       ├── README.md
│       ├── tasks
│       │   ├── app.yml
│       │   ├── Archlinux.yml
│       │   ├── Debian.yml
│       │   ├── logrotate.yml
│       │   ├── main.yml
│       │   ├── nginx.yml
│       │   ├── php-fpm.yml
│       │   ├── RedHat.yml
│       │   ├── ssl.yml
│       │   ├── Suse.yml
│       │   └── verify.yml
│       ├── templates
│       │   ├── app
│       │   │   └── env.j2
│       │   ├── logrotate
│       │   │   ├── app.j2
│       │   │   ├── nginx.j2
│       │   │   └── php-fpm.j2
│       │   ├── nginx
│       │   │   ├── nginx.conf.j2
│       │   │   ├── rate-limit.conf.j2
│       │   │   ├── security-headers.conf.j2
│       │   │   └── site.conf.j2
│       │   └── php-fpm
│       │       ├── opcache.ini.j2
│       │       ├── php-fpm.conf.j2
│       │       ├── php.ini.j2
│       │       └── www.conf.j2
│       └── vars
│           └── main.yml
├── STRUCTURE.md
├── vault.yml
└── vault.yml.disabled

136 directories, 276 files
