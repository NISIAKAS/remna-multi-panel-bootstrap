#!/usr/bin/env bash
set -Eeuo pipefail

OWNER="${OWNER:-NISIAKAS}"
REPO="${REPO:-remna-multi-panel}"
GITHUB_HOST_ALIAS="${GITHUB_HOST_ALIAS:-github.com-remna-multi-panel}"
REPO_SSH="${REPO_SSH:-git@${GITHUB_HOST_ALIAS}:${OWNER}/${REPO}.git}"
REPO_DIR="${REPO_DIR:-/opt/remna-multi-panel}"
KEY_PATH="${KEY_PATH:-/root/.ssh/remna-multi-panel_deploy}"
RUN_MENU="${RUN_MENU:-1}"
SSH_CONFIG="/root/.ssh/config"

log() {
    printf '\n\033[1;36m%s\033[0m\n' "$*"
}

warn() {
    printf '\033[1;33mWARN:\033[0m %s\n' "$*" >&2
}

err() {
    printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2
    exit 1
}

require_root() {
    [ "$(id -u)" -eq 0 ] || err "Запусти installer от root: sudo bash install.sh"
}

install_packages() {
    log "Проверяю зависимости"
    if command -v apt-get >/dev/null 2>&1; then
        apt-get update -qy
        apt-get install -qy git python3 openssh-client ca-certificates curl
        return
    fi

    for tool in git python3 ssh ssh-keygen ssh-keyscan; do
        command -v "$tool" >/dev/null 2>&1 || err "Не найдена команда: $tool"
    done
}

ensure_known_hosts() {
    mkdir -p /root/.ssh
    chmod 700 /root/.ssh
    touch /root/.ssh/known_hosts
    chmod 600 /root/.ssh/known_hosts

    if ! ssh-keygen -F github.com -f /root/.ssh/known_hosts >/dev/null 2>&1; then
        log "Добавляю github.com в known_hosts"
        ssh-keyscan -H github.com >> /root/.ssh/known_hosts 2>/dev/null
    fi
}

ensure_deploy_key() {
    ensure_known_hosts

    if [ ! -f "$KEY_PATH" ]; then
        log "Создаю deploy key для ${OWNER}/${REPO}"
        ssh-keygen -t ed25519 -C "${REPO} deploy $(hostname)" -f "$KEY_PATH" -N ""
    else
        log "Deploy key уже есть: $KEY_PATH"
    fi

    chmod 600 "$KEY_PATH"
    [ -f "${KEY_PATH}.pub" ] && chmod 644 "${KEY_PATH}.pub"
}

ensure_ssh_config() {
    local begin="# BEGIN remna-multi-panel deploy key"
    local end="# END remna-multi-panel deploy key"
    local tmp

    touch "$SSH_CONFIG"
    chmod 600 "$SSH_CONFIG"

    tmp="$(mktemp)"
    sed "/^${begin}$/,/^${end}$/d" "$SSH_CONFIG" > "$tmp"
    cat >> "$tmp" <<TEXT
${begin}
Host ${GITHUB_HOST_ALIAS}
  HostName github.com
  HostKeyAlias github.com
  User git
  IdentityFile ${KEY_PATH}
  IdentitiesOnly yes
  StrictHostKeyChecking yes
${end}
TEXT
    cat "$tmp" > "$SSH_CONFIG"
    rm -f "$tmp"
    chmod 600 "$SSH_CONFIG"
}

print_deploy_key_instructions() {
    log "Добавь этот public key в GitHub Deploy Keys"
    cat <<TEXT
GitHub:
  ${OWNER}/${REPO}
  Settings -> Deploy keys -> Add deploy key

Title:
  $(hostname)-remna-multi-panel

Key:
TEXT
    cat "${KEY_PATH}.pub"
    cat <<TEXT

Важно:
  Allow write access НЕ включать.

TEXT
}

git_with_key() {
    GIT_SSH_COMMAND="ssh -i ${KEY_PATH} -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes" git "$@"
}

wait_for_repo_access() {
    if git_with_key ls-remote "$REPO_SSH" HEAD >/dev/null 2>&1; then
        log "GitHub deploy key уже имеет доступ"
        return
    fi

    print_deploy_key_instructions
    read -r -p "После добавления Deploy Key нажми Enter..."

    if ! git_with_key ls-remote "$REPO_SSH" HEAD >/dev/null 2>&1; then
        err "Нет доступа к ${REPO_SSH}. Проверь, что public key добавлен в Deploy Keys private repo."
    fi
}

clone_or_update_repo() {
    log "Клонирую или обновляю ${REPO_SSH}"
    mkdir -p "$(dirname "$REPO_DIR")"

    if [ -d "${REPO_DIR}/.git" ]; then
        cd "$REPO_DIR"
        git remote set-url origin "$REPO_SSH"
        # Equivalent to: git pull --ff-only with GIT_SSH_COMMAND.
        git_with_key pull --ff-only
        return
    fi

    if [ -e "$REPO_DIR" ]; then
        err "Путь уже существует и это не git repo: $REPO_DIR"
    fi

    # Equivalent to: git clone "$REPO_SSH" "$REPO_DIR" with GIT_SSH_COMMAND.
    git_with_key clone "$REPO_SSH" "$REPO_DIR"
}

install_menu_wrapper() {
    log "Устанавливаю команду menu"
    cd "$REPO_DIR"
    python3 rn-manager.py install-menu
}

main() {
    require_root
    install_packages
    ensure_deploy_key
    ensure_ssh_config
    wait_for_repo_access
    clone_or_update_repo
    install_menu_wrapper

    log "Готово"
    echo "Repo: $REPO_DIR"
    echo "Command: menu"

    if [ "$RUN_MENU" = "1" ]; then
        exec menu
    fi
}

main "$@"
