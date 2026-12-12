#!/usr/bin/env bash
# Pasargad panel installer (interactive).
#
# Usage (on the server, as root):
#   sudo bash install.sh                 # from a checkout of this repository
#   curl -fsSL <raw url to pasargad/install.sh> | sudo bash
#
# It asks a few questions (role, install directory, domain or IP, port, admin login),
# installs Docker when missing, builds the dashboard and the panel image from this source,
# starts the panel, waits for /health and prints the login details.
#
# Environment overrides (optional):
#   PASARGAD_REPO   git URL to clone when the script is not run from a checkout
#   PASARGAD_REF    branch or tag to clone                       (default: arena/3a467ae4-nexguard)
#   PASARGAD_ASSUME_DEFAULTS=1   accept every default without asking

set -Eeuo pipefail

PASARGAD_REPO="${PASARGAD_REPO:-https://github.com/PersianGulf00/NEXGUARD.git}"
PASARGAD_REF="${PASARGAD_REF:-arena/3a467ae4-nexguard}"
DATA_DIR="/var/lib/pasarguard"
CREDENTIALS_FILE="/root/pasargad-credentials.txt"

if [ -t 0 ] || [ "${PASARGAD_ASSUME_DEFAULTS:-0}" = "1" ]; then
    INPUT=/dev/stdin
else
    INPUT=/dev/tty
fi

info() { printf '\033[1;34m[*]\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[+]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[x]\033[0m %s\n' "$*" >&2; exit 1; }

on_error() { die "Installation stopped at line $1. Fix the error above and run the script again."; }
trap 'on_error $LINENO' ERR

ask() {  # ask "question" "default" -> prints answer
    local question="$1" default="$2" answer
    if [ "${PASARGAD_ASSUME_DEFAULTS:-0}" = "1" ]; then
        echo "$default"; return
    fi
    if [ -n "$default" ]; then
        printf '%s [%s]: ' "$question" "$default" >&2
    else
        printf '%s: ' "$question" >&2
    fi
    IFS= read -r answer <"$INPUT" || answer=""
    echo "${answer:-$default}"
}

ask_yes_no() {  # ask_yes_no "question" "y|n" -> returns 0 for yes
    local answer
    answer="$(ask "$1" "$2")"
    case "$answer" in
        [Yy]|[Yy][Ee][Ss]) return 0 ;;
        *) return 1 ;;
    esac
}

random_secret() { openssl rand -hex 12; }

port_in_use() {
    if command -v ss >/dev/null 2>&1; then
        ss -ltn "( sport = :$1 )" 2>/dev/null | tail -n +2 | grep -q .
    else
        (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null
    fi
}

detect_public_ip() {
    curl -fsS --max-time 5 https://api.ipify.org 2>/dev/null || hostname -I 2>/dev/null | awk '{print $1}'
}

install_packages() {
    if command -v apt-get >/dev/null 2>&1; then
        apt-get update -qq
        DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl git openssl ca-certificates iproute2 >/dev/null
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y -q curl git openssl ca-certificates iproute >/dev/null
    elif command -v yum >/dev/null 2>&1; then
        yum install -y -q curl git openssl ca-certificates iproute >/dev/null
    else
        die "Unsupported package manager. Install curl, git and openssl, then run again."
    fi
}

install_docker() {
    if ! command -v docker >/dev/null 2>&1; then
        info "Installing Docker..."
        curl -fsSL https://get.docker.com | sh
    fi
    if ! docker compose version >/dev/null 2>&1; then
        die "Docker Compose plugin is missing. Install 'docker-compose-plugin' and run again."
    fi
    systemctl enable --now docker >/dev/null 2>&1 || true
}

fetch_source() {  # fetch_source <target dir>
    local target="$1" script_dir
    script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || echo "")"
    if [ -n "$script_dir" ] && [ -f "$script_dir/main.py" ] && [ -f "$script_dir/pyproject.toml" ]; then
        info "Using the source in $script_dir"
        mkdir -p "$target"
        cp -a "$script_dir/." "$target/"
    else
        info "Cloning $PASARGAD_REPO ($PASARGAD_REF)..."
        local tmp
        tmp="$(mktemp -d)"
        git clone --depth 1 --branch "$PASARGAD_REF" "$PASARGAD_REPO" "$tmp/src" >/dev/null
        mkdir -p "$target"
        cp -a "$tmp/src/pasargad/." "$target/"
        rm -rf "$tmp"
    fi
}

build_dashboard() {  # build_dashboard <install dir>
    info "Building the dashboard (first run takes a few minutes)..."
    docker run --rm -v "$1/dashboard:/app" -w /app oven/bun:1 sh -c \
        'bun install --frozen-lockfile && VITE_BASE_API=/ bun run build && cp build/index.html build/404.html'
    [ -f "$1/dashboard/build/index.html" ] || die "Dashboard build did not produce dashboard/build/index.html"
}

write_env() {  # write_env <install dir> <port> <domain-or-empty> <admin> <password>
    local dir="$1" port="$2" domain="$3" admin="$4" password="$5"
    {
        echo "UVICORN_HOST=0.0.0.0"
        echo "UVICORN_PORT=$port"
        echo "ROLE=all-in-one"
        echo "SQLALCHEMY_DATABASE_URL=sqlite+aiosqlite:////var/lib/pasarguard/db.sqlite3"
        echo "SUDO_USERNAME=$admin"
        echo "SUDO_PASSWORD=$password"
        if [ -n "$domain" ]; then
            echo "PASSKEY_RP_ID=$domain"
            echo "PASSKEY_ORIGIN=https://$domain"
        fi
    } >"$dir/.env"
    chmod 600 "$dir/.env"
}

write_compose() {  # write_compose <install dir>
    cat >"$1/docker-compose.yml" <<'EOF'
services:
  pasargad:
    build: .
    image: pasargad-local:latest
    restart: always
    env_file: .env
    network_mode: host
    volumes:
      - /var/lib/pasarguard:/var/lib/pasarguard
EOF
}

wait_for_health() {  # wait_for_health <url>
    local url="$1" i
    for i in $(seq 1 90); do
        if curl -fsS --max-time 3 "$url" >/dev/null 2>&1; then
            return 0
        fi
        sleep 2
    done
    return 1
}

main() {
    [ "$(id -u)" -eq 0 ] || die "Run this installer as root (sudo bash install.sh)."

    echo
    echo "==============================="
    echo "  Pasargad panel installer"
    echo "==============================="
    echo

    # 1) Role of this server
    info "What is this server for?"
    echo "    1) Panel (the control panel and dashboard)"
    echo "    2) Node (proxy node that connects to a panel)"
    local role
    role="$(ask "Choose 1 or 2" "1")"
    if [ "$role" = "2" ]; then
        warn "The node software is a separate project and is not part of this repository."
        warn "This installer only sets up the panel for now. Install the node from its own project,"
        warn "then add the server from the panel's Nodes page."
        exit 0
    fi

    # 2) Install directory
    local install_dir
    install_dir="$(ask "Install directory" "/opt/pasargad")"

    # 3) Domain or IP
    local public_ip domain host
    public_ip="$(detect_public_ip || true)"
    domain="$(ask "Domain for the panel (leave empty to use the server IP)" "")"
    if [ -n "$domain" ]; then
        host="$domain"
    else
        host="${public_ip:-your-server-ip}"
    fi

    # 4) Port
    local port
    while true; do
        port="$(ask "Panel port" "8000")"
        if ! [[ "$port" =~ ^[0-9]+$ ]] || [ "$port" -lt 1 ] || [ "$port" -gt 65535 ]; then
            warn "Port must be a number between 1 and 65535."
            continue
        fi
        if port_in_use "$port"; then
            warn "Port $port is already in use. Choose another one."
            continue
        fi
        break
    done

    # 5) Admin login
    local admin password generated=0
    admin="$(ask "Admin username" "admin")"
    password="$(ask "Admin password (leave empty to generate one)" "")"
    if [ -z "$password" ]; then
        password="$(random_secret)"
        generated=1
    fi

    # 6) Summary and confirmation
    echo
    info "Summary"
    echo "    Install directory : $install_dir"
    echo "    Panel address     : http://$host:$port/dashboard/"
    echo "    Admin username    : $admin"
    echo "    Data directory    : $DATA_DIR"
    if [ -n "$domain" ]; then
        echo "    HTTPS             : put the panel behind a reverse proxy (Caddy/Nginx) with a certificate"
    fi
    echo
    if ! ask_yes_no "Continue with these settings?" "y"; then
        die "Cancelled. Nothing was changed."
    fi

    info "Installing system packages..."
    install_packages
    install_docker

    fetch_source "$install_dir"
    build_dashboard "$install_dir"

    mkdir -p "$DATA_DIR"
    write_env "$install_dir" "$port" "$domain" "$admin" "$password"
    write_compose "$install_dir"

    info "Building the panel image and starting the service..."
    (cd "$install_dir" && docker compose up -d --build)

    info "Waiting for the panel to start..."
    if ! wait_for_health "http://127.0.0.1:$port/health"; then
        warn "The panel did not answer /health in time. Recent logs:"
        (cd "$install_dir" && docker compose logs --tail 60) || true
        die "Installation finished with errors."
    fi

    {
        echo "Pasargad panel"
        echo "Dashboard : http://$host:$port/dashboard/"
        echo "API docs  : http://$host:$port/docs"
        echo "Username  : $admin"
        echo "Password  : $password"
    } >"$CREDENTIALS_FILE"
    chmod 600 "$CREDENTIALS_FILE"

    echo
    ok "Pasargad panel is running."
    echo "    Dashboard : http://$host:$port/dashboard/"
    echo "    Username  : $admin"
    if [ "$generated" = "1" ]; then
        echo "    Password  : $password   (generated; also saved in $CREDENTIALS_FILE)"
    else
        echo "    Password  : the one you entered (also saved in $CREDENTIALS_FILE)"
    fi
    echo
    echo "Useful commands:"
    echo "    cd $install_dir && docker compose logs -f     # logs"
    echo "    cd $install_dir && docker compose restart     # restart"
}

main "$@"
