roles/kubernetes/
├── defaults/
│   └── main.yml                # Toàn bộ biến cấu hình (version, CNI, API LB, addons...)
├── handlers/
│   └── main.yml                # Restart containerd/kubelet, reload haproxy/keepalived
├── meta/
│   └── main.yml                # Metadata role
├── templates/
│   ├── k8s-api-haproxy.cfg.j2  # HAProxy TCP passthrough cho kube-apiserver
│   ├── k8s-api-keepalived.conf.j2  # Keepalived VRRP VIP cho API endpoint
│   ├── k8s-api-lb-healthcheck.sh.j2 # Script health check /healthz qua HAProxy
│   └── etcd-backup-cronjob.yaml.j2  # Secret + CronJob backup etcd lên S3
├── tasks/
│   ├── main.yml                # Điều phối: preflight -> common -> LB -> CP -> worker -> addons -> verify
│   ├── preflight.yml           # Validate biến, HA endpoint, API LB, vault, addons
│   ├── common/                 # Chuẩn bị node
│   │   ├── main.yml
│   │   ├── os_debian.yml
│   │   ├── os_redhat.yml
│   │   ├── system.yml          # Swap, kernel modules, sysctl, firewall
│   │   ├── containerd.yml
│   │   └── kubernetes.yml      # kubelet/kubeadm/kubectl + hold version
│   ├── loadbalancer/           # API Load Balancer (HAProxy + Keepalived)
│   │   ├── main.yml
│   │   ├── install.yml         # Packages + SELinux port label
│   │   ├── configure.yml       # sysctl, HAProxy/Keepalived config + validate
│   │   └── service.yml         # Service enabled/started
│   ├── control_plane/          # Khởi tạo cluster & mạng CNI
│   │   ├── main.yml
│   │   ├── init.yml
│   │   ├── join.yml
│   │   ├── kubeconfig.yml
│   │   └── cni.yml             # Cilium / Calico / Flannel
│   ├── worker/                 # Join worker node
│   │   ├── main.yml
│   │   └── join.yml
│   ├── addons/
│   │   ├── main.yml
│   │   ├── cert_manager.yml    # (placeholder)
│   │   ├── longhorn.yml        # (placeholder)
│   │   ├── metallb.yml         # (placeholder)
│   │   ├── metrics_server.yml  # (placeholder)
│   │   ├── nginx_ingress.yml   # (placeholder)
│   │   └── etcd_backup.yml     # CronJob backup etcd
│   └── verify.yml              # Kiểm tra Node, CoreDNS, API /healthz qua endpoint/LB
└── README.md
