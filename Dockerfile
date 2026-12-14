
# ============================================================
# Dockerfile - ITLabVN Ansible Automation
# Python 3.14 + Ansible 14.7.0
# ============================================================

FROM python:3.14-slim

LABEL maintainer="ITLabVN DevOps"
LABEL description="Ansible automation environment"

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    ANSIBLE_COLLECTIONS_PATH=/usr/share/ansible/collections \
    ANSIBLE_CONFIG=/workspace/ansible.cfg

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
    && rm -rf /var/lib/apt/lists/*

# ------------------------------------------------------------
# Python dependencies
# ------------------------------------------------------------
RUN python -m pip install --no-cache-dir --upgrade pip \
    && python -m pip install --no-cache-dir \
        "ansible==14.7.0" \
        kubernetes \
        PyYAML \
        jsonpatch \
        cryptography

# ------------------------------------------------------------
# Ansible collections
# ------------------------------------------------------------
COPY requirements.yml /tmp/requirements.yml

RUN ansible-galaxy collection install \
        -r /tmp/requirements.yml \
        -p /usr/share/ansible/collections \
    && rm -f /tmp/requirements.yml

# ------------------------------------------------------------
# Workspace
# ------------------------------------------------------------
WORKDIR /workspace

# Default command
ENTRYPOINT ["ansible-playbook"]
