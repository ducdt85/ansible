roles/kubernetes/
├── defaults/
│   └── main.yml                # Tập trung toàn bộ biến cấu hình (version, CNI, addons...)
├── handlers/
│   └── main.yml                # Restart containerd, kubelet, daemon-reload
├── meta/
│   └── main.yml                # Một file meta duy nhất cho toàn bộ role
├── tasks/
│   ├── main.yml                # Điều phối luồng chạy dựa trên group_names (master/worker)
│   ├── common/                 # Chuẩn bị node (gộp từ common, install, prerequisites)
│   │   ├── main.yml
│   │   ├── os_debian.yml
│   │   ├── os_redhat.yml
│   │   ├── system.yml          # Gộp setup.yml, sysctl.yml, firewall.yml
│   │   ├── containerd.yml
│   │   └── kubernetes.yml      # Gộp packages.yml và kubelet.yml
│   ├── control_plane/          # Khởi tạo cluster & mạng CNI
│   │   ├── main.yml
│   │   ├── init.yml
│   │   ├── join.yml
│   │   ├── kubeconfig.yml
│   │   └── cni.yml             # Gộp deploy, calico, cilium, flannel (dùng điều kiện when)
│   ├── worker/                 # Join worker node
│   │   ├── main.yml
│   │   └── join.yml
│   ├── addons/                 # Gộp các addons thành 1 file/nhóm gọn nhẹ
│   │   ├── main.yml
│   │   ├── cert_manager.yml
│   │   ├── longhorn.yml
│   │   ├── metallb.yml
│   │   ├── metrics_server.yml
│   │   └── nginx_ingress.yml
│   └── verify.yml              # Kiểm tra trạng thái cụm sau cài đặt
└── README.md
