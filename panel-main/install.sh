#!/usr/bin/env bash
# ==============================================================================
#  NEXGUARD · automatic installer
# ------------------------------------------------------------------------------
#  One command (fresh server, root):
#     curl -fsSL https://raw.githubusercontent.com/PersianGulf00/NEXGUARD/main/panel-main/install.sh | sudo bash
#
#  Or from a checkout:
#     sudo bash install.sh
#
#  Options (environment variables or flags):
#     --dir PATH        install directory            (default /opt/nexguard)
#     --port PORT       panel port                   (default 8000)
#     --domain HOST     public domain for panels/links (default: server IP)
#     --ref REF         git branch/tag to install    (default main)
#     --repo URL        repository to clone          (default PersianGulf00/NEXGUARD)
#     --no-docker       never try to install Docker
#     --uninstall       stop and remove the installation
#     --help            this message
# ==============================================================================
set -Eeuo pipefail

REPO_URL="${NEXGUARD_REPO:-https://github.com/PersianGulf00/NEXGUARD.git}"
REPO_REF="${NEXGUARD_REF:-main}"
REPO_SUBDIR="${NEXGUARD_SUBDIR:-panel-main}"
INSTALL_DIR="${NEXGUARD_DIR:-/opt/nexguard}"
PANEL_PORT="${NEXGUARD_PORT:-8000}"
DOMAIN="${NEXGUARD_DOMAIN:-}"
ASSUME_DOCKER=1
UNINSTALL=0

# ---------------------------------------------------------------- pretty output
if [[ -t 1 ]]; then
  C_RESET=$'\033[0m'; C_BOLD=$'\033[1m'; C_DIM=$'\033[2m'
  C_MINT=$'\033[38;5;49m'; C_CYAN=$'\033[38;5;45m'; C_RED=$'\033[38;5;203m'; C_YEL=$'\033[38;5;221m'
else
  C_RESET=''; C_BOLD=''; C_DIM=''; C_MINT=''; C_CYAN=''; C_RED=''; C_YEL=''
fi

step()  { printf '%s▸%s %s\n' "$C_MINT" "$C_RESET" "$*"; }
info()  { printf '  %s%s%s\n' "$C_DIM" "$*" "$C_RESET"; }
ok()    { printf '%s✓%s %s\n' "$C_MINT" "$C_RESET" "$*"; }
warn()  { printf '%s!%s %s\n' "$C_YEL" "$C_RESET" "$*"; }
die()   { printf '%s✗ %s%s\n' "$C_RED" "$*" "$C_RESET" >&2; exit 1; }

banner() {
  printf '\n%s' "$C_MINT"
  cat <<'ART'
   ███╗   ██╗███████╗██╗  ██╗ ██████╗ ██╗   ██╗ █████╗ ██████╗ ██████╗
   ████╗  ██║██╔════╝╚██╗██╔╝██╔════╝ ██║   ██║██╔══██╗██╔══██╗██╔══██╗
   ██╔██╗ ██║█████╗   ╚███╔╝ ██║  ███╗██║   ██║███████║██████╔╝██║  ██║
   ██║╚██╗██║██╔══╝   ██╔██╗ ██║   ██║██║   ██║██╔══██║██╔══██╗██║  ██║
   ██║ ╚████║███████╗██╔╝ ██╗╚██████╔╝╚██████╔╝██║  ██║██║  ██║██████╔╝
   ╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝ ╚═════╝  ╚═════╝ ╚═╝  ╚═╝╚═╝  ╚═╝╚═════╝
ART
  printf '%s  network control plane · automatic installer\n\n' "$C_CYAN"
}

usage() {
  cat <<'USAGE'

  NEXGUARD · automatic installer

  Usage:
    curl -fsSL <install.sh-url> | sudo bash
    sudo bash install.sh [options]

  Options:
    --dir PATH        install directory                 (default /opt/nexguard)
    --port PORT       panel port                        (default 8000)
    --domain HOST     public domain (enables HTTPS/secure cookies + passkeys)
    --ref REF         git branch or tag to install      (default main)
    --repo URL        repository to clone
    --no-docker       never install Docker automatically
    --uninstall       stop and remove the installation
    --help            show this message

  Environment equivalents:
    NEXGUARD_DIR, NEXGUARD_PORT, NEXGUARD_DOMAIN, NEXGUARD_REF, NEXGUARD_REPO

USAGE
  exit 0
}

# ------------------------------------------------------------------ arg parsing
while [[ $# -gt 0 ]]; do
  case "$1" in
    --dir) INSTALL_DIR="${2:?}"; shift 2 ;;
    --port) PANEL_PORT="${2:?}"; shift 2 ;;
    --domain) DOMAIN="${2:?}"; shift 2 ;;
    --ref) REPO_REF="${2:?}"; shift 2 ;;
    --repo) REPO_URL="${2:?}"; shift 2 ;;
    --no-docker) ASSUME_DOCKER=0; shift ;;
    --uninstall) UNINSTALL=1; shift ;;
    -h|--help) usage ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
done

[[ "$PANEL_PORT" =~ ^[0-9]+$ ]] || die "port must be numeric"
[[ "$PANEL_PORT" -ge 1 && "$PANEL_PORT" -le 65535 ]] || die "port out of range"

# --------------------------------------------------------------- source lookup
# If this script sits inside a NEXGUARD checkout, install from that tree.
SCRIPT_PATH="${BASH_SOURCE[0]:-}"
if [[ -n "$SCRIPT_PATH" && -f "$SCRIPT_PATH" ]]; then
  SELF_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd)"
  if [[ -f "$SELF_DIR/docker-compose.yml" && -d "$SELF_DIR/app" ]]; then
    SRC_DIR="$SELF_DIR"
  fi
fi
SRC_DIR="${SRC_DIR:-$INSTALL_DIR}"

if [[ "$(id -u)" -ne 0 ]]; then
  die "run as root: sudo bash $0   (or: curl -fsSL <url> | sudo bash)"
fi

# ------------------------------------------------------------------- docker bits
COMPOSE=""
detect_compose() {
  if docker compose version >/dev/null 2>&1; then COMPOSE="docker compose"
  elif command -v docker-compose >/dev/null 2>&1; then COMPOSE="docker-compose"
  else COMPOSE=""; fi
}

install_docker() {
  command -v docker >/dev/null 2>&1 && { detect_compose; [[ -n "$COMPOSE" ]] && return 0; }

  if [[ "$ASSUME_DOCKER" -eq 0 ]]; then
    die "Docker/compose is missing and --no-docker was given"
  fi

  step "Installing Docker Engine + compose plugin"
  command -v curl >/dev/null 2>&1 || die "curl is required to install Docker"

  if command -v apt-get >/dev/null 2>&1; then
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq && apt-get install -y -qq ca-certificates curl gnupg git >/dev/null
  elif command -v dnf >/dev/null 2>&1; then
    dnf install -y -q curl ca-certificates git >/dev/null
  elif command -v yum >/dev/null 2>&1; then
    yum install -y -q curl ca-certificates git >/dev/null
  fi

  if ! command -v docker >/dev/null 2>&1; then
    curl -fsSL https://get.docker.com -o /tmp/get-docker.sh
    sh /tmp/get-docker.sh >/dev/null 2>&1 || die "Docker installation failed"
    rm -f /tmp/get-docker.sh
  fi

  if command -v systemctl >/dev/null 2>&1; then
    systemctl enable --now docker >/dev/null 2>&1 || true
  elif command -v service >/dev/null 2>&1; then
    service docker start >/dev/null 2>&1 || true
  fi

  detect_compose
  [[ -n "$COMPOSE" ]] || die "docker compose plugin not available after install"
  ok "Docker ready"
}

# ------------------------------------------------------------------- uninstall
if [[ "$UNINSTALL" -eq 1 ]]; then
  banner
  step "Removing NEXGUARD from $SRC_DIR"
  detect_compose
  if [[ -n "$COMPOSE" && -f "$SRC_DIR/docker-compose.yml" ]]; then
    ( cd "$SRC_DIR" && $COMPOSE down --remove-orphans ) || true
  fi
  if [[ -d "$INSTALL_DIR" && ( "$SRC_DIR" == "$INSTALL_DIR" || "$SRC_DIR" == "$INSTALL_DIR"/* ) ]]; then
    rm -rf "$INSTALL_DIR"
    ok "removed $INSTALL_DIR"
  else
    ok "containers stopped (source kept at $SRC_DIR)"
  fi
  info "panel data lives in /var/lib/nexguard — remove it manually if you want a clean slate"
  exit 0
fi

# ----------------------------------------------------------------------- main
banner
step "Preflight"
install_docker
command -v curl >/dev/null 2>&1 || die "curl is required"

# -- fetch source -------------------------------------------------------------
if [[ ! -f "$SRC_DIR/docker-compose.yml" ]]; then
  step "Fetching NEXGUARD ($REPO_REF)"
  command -v git >/dev/null 2>&1 || install_docker
  command -v git >/dev/null 2>&1 || die "git is required"
  rm -rf "$INSTALL_DIR"
  mkdir -p "$(dirname "$INSTALL_DIR")"
  git clone --depth 1 --branch "$REPO_REF" "$REPO_URL" "$INSTALL_DIR" >/dev/null 2>&1 \
    || die "could not clone $REPO_URL ($REPO_REF)"
  SRC_DIR="$INSTALL_DIR/$REPO_SUBDIR"
  [[ -f "$SRC_DIR/docker-compose.yml" ]] || die "compose file not found in $SRC_DIR"
fi
SRC_DIR="$(cd "$SRC_DIR" && pwd)"
ok "source: $SRC_DIR"

# -- environment --------------------------------------------------------------
step "Configuring environment"
ENV_FILE="$SRC_DIR/.env"
PUBLIC_HOST="${DOMAIN:-$(curl -4 -fsS --max-time 5 https://api.ipify.org 2>/dev/null || hostname -I 2>/dev/null | awk '{print $1}')}"
PUBLIC_HOST="${PUBLIC_HOST:-127.0.0.1}"
SCHEME="http"
[[ -n "$DOMAIN" ]] && SCHEME="https"

if [[ -f "$ENV_FILE" ]]; then
  warn "$ENV_FILE already exists — keeping your settings"
  PORT_IN_USE="$(grep -E '^UVICORN_PORT' "$ENV_FILE" | head -1 | sed 's/[^0-9]*//g' || true)"
  [[ -n "${PORT_IN_USE:-}" ]] && PANEL_PORT="$PORT_IN_USE"
else
  cp "$SRC_DIR/.env.example" "$ENV_FILE"
  sed -i.bak \
    -e "s|^UVICORN_HOST .*|UVICORN_HOST = \"0.0.0.0\"|" \
    -e "s|^UVICORN_PORT .*|UVICORN_PORT = ${PANEL_PORT}|" \
    "$ENV_FILE"
  {
    printf '\n## ---- written by install.sh ----\n'
    printf 'DOCS = True\n'
    printf 'DEBUG = False\n'
    # keep SQLite inside the mounted volume so re-creating the container never loses data
    printf 'SQLALCHEMY_DATABASE_URL = "sqlite+aiosqlite:////var/lib/nexguard/db.sqlite3"\n'
    if [[ -n "$DOMAIN" ]]; then
      printf 'ALLOWED_ORIGINS = "https://%s,http://%s"\n' "$DOMAIN" "$DOMAIN"
      printf 'PASSKEY_RP_ID = "%s"\n' "$DOMAIN"
      printf 'PASSKEY_ORIGIN = "https://%s"\n' "$DOMAIN"
      printf 'UVICORN_PROXY_HEADERS = True\n'
      printf 'UVICORN_FORWARDED_ALLOW_IPS = "127.0.0.1"\n'
    else
      printf 'ALLOWED_ORIGINS = "*"\n'
    fi
  } >> "$ENV_FILE"
  rm -f "$ENV_FILE.bak"
  chmod 600 "$ENV_FILE"
  ok ".env written (port $PANEL_PORT)"
fi

mkdir -p /var/lib/nexguard

# -- build & start ------------------------------------------------------------
step "Building images (first run compiles the dashboard — this can take a few minutes)"
( cd "$SRC_DIR" && $COMPOSE build ) || die "image build failed"
step "Starting NEXGUARD"
( cd "$SRC_DIR" && $COMPOSE up -d --remove-orphans ) || die "could not start the containers"

# -- wait for API -------------------------------------------------------------
step "Waiting for the panel to answer on port $PANEL_PORT"
HEALTH_URL="http://127.0.0.1:${PANEL_PORT}/health"
READY=0
for i in $(seq 1 90); do
  if curl -fsS --max-time 3 "$HEALTH_URL" >/dev/null 2>&1; then READY=1; break; fi
  sleep 2
  [[ $((i % 10)) -eq 0 ]] && info "still starting… (${i}/90)"
done
if [[ "$READY" -ne 1 ]]; then
  warn "panel did not report healthy in time"
  info "show the logs with:  cd $SRC_DIR && $COMPOSE logs -n 120"
else
  ok "panel is healthy"
fi

# -- owner setup key ----------------------------------------------------------
step "Creating a one-time owner setup key"
TEMP_KEY="$( ( cd "$SRC_DIR" && $COMPOSE exec -T nexguard nexguard-cli generate-temp-key ) 2>&1 || true )"
KEY_VALUE="$(printf '%s' "$TEMP_KEY" \
    | sed -E 's/\x1B\[[0-9;]*[A-Za-z]//g' \
    | sed -n 's/.*Temp key:[[:space:]]*//p' \
    | tr -d '\r' | awk 'NF' | tail -1)"

print_summary() {
  printf '\n%s══════════════════════════════════════════════════════════════%s\n' "$C_MINT" "$C_RESET"
  printf ' %sNEXGUARD is installed%s\n' "$C_BOLD" "$C_RESET"
  printf '%s══════════════════════════════════════════════════════════════%s\n' "$C_MINT" "$C_RESET"
  printf '  panel      %s%s://%s:%s/dashboard/%s\n' "$C_CYAN" "$SCHEME" "$PUBLIC_HOST" "$PANEL_PORT" "$C_RESET"
  printf '  api docs   %s%s://%s:%s/docs%s\n' "$C_CYAN" "$SCHEME" "$PUBLIC_HOST" "$PANEL_PORT" "$C_RESET"
  printf '  directory  %s\n' "$SRC_DIR"
  printf '  data       %s\n' "/var/lib/nexguard"
  if [[ -n "${KEY_VALUE:-}" ]]; then
    printf '\n  setup key  %s%s%s  %s(valid 5 minutes, single use)%s\n' "$C_BOLD" "$KEY_VALUE" "$C_RESET" "$C_DIM" "$C_RESET"
    printf '  %sOpen the dashboard → "Owner access" → paste the key to create your account.%s\n' "$C_DIM" "$C_RESET"
  else
    printf '\n  %sGenerate a setup key at any time:%s\n' "$C_DIM" "$C_RESET"
    printf '    cd %s && %s exec nexguard nexguard-cli generate-temp-key\n' "$SRC_DIR" "$COMPOSE"
  fi
  printf '\n  %slifecycle%s\n' "$C_DIM" "$C_RESET"
  printf '    cd %s && %s ps            # status\n' "$SRC_DIR" "$COMPOSE"
  printf '    cd %s && %s logs -f       # live logs\n' "$SRC_DIR" "$COMPOSE"
  printf '    cd %s && git pull && %s up -d --build   # update\n' "$SRC_DIR" "$COMPOSE"
  printf '%s══════════════════════════════════════════════════════════════%s\n\n' "$C_MINT" "$C_RESET"
}
print_summary

if [[ -n "${KEY_VALUE:-}" ]]; then
  info "the setup key expires in 5 minutes — rerun the command below if you miss it:"
  info "  cd $SRC_DIR && $COMPOSE exec nexguard nexguard-cli generate-temp-key"
fi
