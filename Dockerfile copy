# ============================================================
# Dockerfile - ITLabVN Ansible Automation
# Python 3.14 + Ansible Core (Optimized for minimal size)
# ============================================================

FROM python:3.14-slim

LABEL maintainer="ITLabVN DevOps"
LABEL description="Ansible automation environment"

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    TMPDIR=/var/tmp \
    ANSIBLE_COLLECTIONS_PATH=/usr/share/ansible/collections \
    ANSIBLE_CONFIG=/workspace/ansible.cfg \
    KUBECONFIG=/root/.kube/config

ARG HELM_VERSION="v3.17.1"    

# ------------------------------------------------------------
# System dependencies
# ------------------------------------------------------------
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        openssh-client \
        sshpass \
        git \
        rsync \
        curl \
        ca-certificates \
        gnupg \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/* /var/tmp/*

# ------------------------------------------------------------
# Install Helm binary for Kubernetes deployments
# ------------------------------------------------------------
RUN set -eux; \
    case "$(dpkg --print-architecture)" in \
        amd64) HELM_ARCH=amd64 ;; \
        arm64) HELM_ARCH=arm64 ;; \
        armhf) HELM_ARCH=arm ;; \
        *) echo "Unsupported architecture: $(dpkg --print-architecture)" >&2; exit 1 ;; \
    esac; \
    curl -fsSL "https://get.helm.sh/helm-${HELM_VERSION}-linux-${HELM_ARCH}.tar.gz" -o /tmp/helm.tar.gz; \
    tar -xzf /tmp/helm.tar.gz -C /tmp; \
    install -m 0755 "/tmp/linux-${HELM_ARCH}/helm" /usr/local/bin/helm; \
    helm version; \
    rm -rf /tmp/helm.tar.gz "/tmp/linux-${HELM_ARCH}" /var/tmp/*

# ------------------------------------------------------------
# Python dependencies
# ------------------------------------------------------------
RUN python -m pip install --upgrade pip \
    && python -m pip install \
        "ansible==14.7.0" \
        kubernetes \
        PyYAML \
        jsonpatch \
        cryptography \
    && rm -rf /var/tmp/* /root/.cache

# ------------------------------------------------------------
# Ansible collections
# ------------------------------------------------------------
COPY requirements.yml /tmp/requirements.yml

RUN set -eux; \
    ansible-galaxy collection install \
        -r /tmp/requirements.yml \
        -p /usr/share/ansible/collections || \
    ansible-galaxy collection install \
        https://github.com/prometheus-community/ansible/releases/download/0.30.2/prometheus-prometheus-0.30.2.tar.gz \
        -p /usr/share/ansible/collections; \
    ansible-doc community.general.modprobe >/dev/null; \
    ansible-doc community.general.seport >/dev/null; \
    ansible-doc ansible.posix.sysctl >/dev/null; \
    ansible-doc kubernetes.core.k8s >/dev/null; \
    ansible-doc kubernetes.core.helm >/dev/null; \
    ansible-galaxy collection list | grep -q 'prometheus.prometheus'; \
    rm -rf /tmp/requirements.yml /var/tmp/* /root/.ansible

# ------------------------------------------------------------
# Kubeconfig directory (mounted from host ~/.kube at runtime)
# ------------------------------------------------------------
RUN mkdir -p /root/.kube

# ------------------------------------------------------------
# Workspace
# ------------------------------------------------------------
WORKDIR /workspace

# Default command
ENTRYPOINT ["ansible-playbook"]
