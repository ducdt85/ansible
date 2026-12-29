# ITLABVN Ansible Docker Manager
# chmod +x ansible-docker.sh

# # Build image and start container
# ./ansible-docker.sh up

# # Configure alias
# ./ansible-docker.sh alias

# # Load alias into current terminal
# source ~/.bashrc

# # Check container
# ./ansible-docker.sh status

# # Run Ansible normally
# ansible-playbook \
#   -i inventories/vagrant-k8s \
#   -l k8s-master-1 \
#   playbooks/kubernetes.yml -Dv

#!/usr/bin/env bash

set -Eeuo pipefail

# ============================================================
# Configuration
# ============================================================

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

IMAGE_NAME="itlabvn-ansible"
IMAGE_TAG="latest"
CONTAINER_NAME="itlabvn-ansible"
DOCKER_IMAGE="${IMAGE_NAME}:${IMAGE_TAG}"

SSH_DIR="${HOME}/.ssh"
KUBE_DIR="${HOME}/.kube"
OS_TYPE="$(uname)"

# ============================================================
# Logging
# ============================================================

log() {
    echo -e "\033[1;32m[INFO]\033[0m $*"
}

warn() {
    echo -e "\033[1;33m[WARN]\033[0m $*"
}

error() {
    echo -e "\033[1;31m[ERROR]\033[0m $*" >&2
    exit 1
}

# ============================================================
# Validation
# ============================================================

check_docker() {
    command -v docker >/dev/null 2>&1 || error "Docker is not installed."
    docker info >/dev/null 2>&1 || error "Docker daemon is not running."
}

check_project() {
    [[ -f "${PROJECT_DIR}/Dockerfile" ]] || error "Dockerfile not found."
    [[ -f "${PROJECT_DIR}/requirements.yml" ]] || error "requirements.yml not found."
}

check_container() {
    docker container inspect "${CONTAINER_NAME}" >/dev/null 2>&1 \
        || error "Container not found. Run: $0 up"

    [[ "$(docker inspect -f '{{.State.Running}}' "${CONTAINER_NAME}")" == "true" ]] \
        || error "Container is not running. Run: $0 up"
}

# ============================================================
# Build Docker image
# ============================================================

build() {
    check_docker
    check_project

    log "Building Docker image: ${DOCKER_IMAGE}"

    docker build \
        --pull \
        --tag "${DOCKER_IMAGE}" \
        "${PROJECT_DIR}"

    log "Docker image built successfully."
}

# ============================================================
# Start container
# ============================================================

up() {
    check_docker
    check_project

    # Always build image before starting
    build

    # Remove existing container
    if docker container inspect "${CONTAINER_NAME}" >/dev/null 2>&1; then
        log "Removing existing container: ${CONTAINER_NAME}"
        docker rm -f "${CONTAINER_NAME}" >/dev/null
    fi

    log "Starting container: ${CONTAINER_NAME}"

    # Ensure host kubeconfig directory exists before bind-mounting
    mkdir -p "${KUBE_DIR}"

    docker run -d \
        --name "${CONTAINER_NAME}" \
        --hostname "${CONTAINER_NAME}" \
        --network host \
        --restart unless-stopped \
        -v "${SSH_DIR}:/root/.ssh:ro" \
        -v "${KUBE_DIR}:/root/.kube:ro" \
        -v /etc/hosts:/etc/hosts \
        -v "${PROJECT_DIR}:/workspace:Z" \
        -w /workspace \
        -e ANSIBLE_CONFIG=/workspace/ansible.cfg \
        -e ANSIBLE_HOST_KEY_CHECKING=False \
        --entrypoint /bin/bash \
        "${DOCKER_IMAGE}" \
        -c 'while true; do sleep 3600; done'

    log "Container started successfully."
    status
}

# ============================================================
# Stop and remove container
# ============================================================

down() {
    check_docker

    if docker container inspect "${CONTAINER_NAME}" >/dev/null 2>&1; then
        log "Removing container: ${CONTAINER_NAME}"
        docker rm -f "${CONTAINER_NAME}" >/dev/null
    else
        warn "Container does not exist."
    fi
}

# ============================================================
# Restart container
# ============================================================

restart() {
    down
    up
}

# ============================================================
# Enter container shell
# ============================================================

shell() {
    check_docker
    check_container

    docker exec -it "${CONTAINER_NAME}" /bin/bash
}

# ============================================================
# Run Ansible playbook
# ============================================================

run_playbook() {
    check_docker
    check_container

    docker exec -it "${CONTAINER_NAME}" ansible-playbook "$@"
}

# ============================================================
# Container status
# ============================================================

status() {
    check_docker

    docker ps -a \
        --filter "name=^${CONTAINER_NAME}$" \
        --format "table {{.Names}}\t{{.Status}}\t{{.Image}}"
}

# ============================================================
# Container logs
# ============================================================

logs() {
    check_docker
    docker logs -f "${CONTAINER_NAME}"
}

# ============================================================
# Configure shell alias
# ============================================================

configure_alias() {
    local shell_profile="$1"
    local alias_line="alias ansible-playbook='docker exec -it ${CONTAINER_NAME} ansible-playbook'"

    [[ -f "${shell_profile}" ]] || touch "${shell_profile}"

    if grep -Fqx "${alias_line}" "${shell_profile}"; then
        log "Alias already configured in ${shell_profile}"
    else
        echo "" >> "${shell_profile}"
        echo "# ITLABVN Ansible Docker alias" >> "${shell_profile}"
        echo "${alias_line}" >> "${shell_profile}"
        log "Alias added to ${shell_profile}"
    fi

    log "Run: source ${shell_profile}"
}

set_alias() {
    case "${OS_TYPE}" in
        Linux)
            if grep -qiE 'ubuntu|fedora|debian' /etc/os-release; then
                configure_alias "${HOME}/.bashrc"
            else
                warn "Unsupported Linux distribution for automatic alias setup."
            fi
            ;;
        Darwin)
            configure_alias "${HOME}/.bash_profile"
            ;;
        *)
            error "Unsupported operating system: ${OS_TYPE}"
            ;;
    esac
}

# ============================================================
# Remove image and container
# ============================================================

clean() {
    check_docker
    down

    if docker image inspect "${DOCKER_IMAGE}" >/dev/null 2>&1; then
        log "Removing image: ${DOCKER_IMAGE}"
        docker rmi "${DOCKER_IMAGE}"
    fi
}

# ============================================================
# Usage
# ============================================================

usage() {
    cat <<EOF

ITLABVN Ansible Docker Manager

Usage:
  $0 {build|up|down|restart|shell|run|status|logs|alias|clean}

Commands:
  build       Build Docker image
  up          Build image and start container
  down        Stop and remove container
  restart     Rebuild image and recreate container
  shell       Enter container shell
  run         Execute Ansible playbook
  status      Show container status
  logs        Follow container logs
  alias       Configure ansible-playbook alias
  clean       Remove container and image

Examples:

  $0 build
  $0 up
  $0 shell

  $0 run -i inventories/vagrant-k8s \\
      -l k8s-master-1 playbooks/kubernetes.yml -Dv

  $0 status
  $0 alias
  $0 down
  $0 clean

EOF
}

# ============================================================
# Main
# ============================================================

case "${1:-help}" in
    build)   build ;;
    up)      up ;;
    down)    down ;;
    restart) restart ;;
    shell)   shell ;;
    run)
        shift
        run_playbook "$@"
        ;;
    status)  status ;;
    logs)    logs ;;
    alias)   set_alias ;;
    clean)   clean ;;
    help|-h|--help) usage ;;
    *) error "Invalid command: $1" ;;
esac

