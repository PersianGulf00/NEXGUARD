#!/usr/bin/env bash
# =============================================================================
#  NEXA · automatic installer   (Ubuntu / Debian / CentOS / Rocky / Alma / Fedora)
#
#  One-liner:
#     curl -fsSL https://raw.githubusercontent.com/<owner>/<repo>/main/install.sh \
#       | sudo bash -s -- --domain analyze.example.com
#
#  What it does, end to end:
#     1. installs Docker (if missing) and enables it on boot
#     2. fetches the source (or uses the local checkout when run from source)
#     3. writes .env (domain, ACME email, timezone)
#     4. builds the API image (with the sing-box engine) and the edge image
#     5. starts both containers behind Caddy with a free Let's Encrypt certificate
#     6. waits until https://<domain>/api/health answers and prints the URL
#
#  Nothing else to do afterwards - no keys, no manual owner, no reverse proxy.
# =============================================================================
set -Eeuo pipefail

C_MINT=$'\033[38;5;121m'
C_AZURE=$'\033[38;5;111m'
C_DIM=$'\033[2m'
C_BOLD=$'\033[1m'
C_RED=$'\033[38;5;203m'
C_YELLOW=$'\033[38;5;221m'
C_RESET=$'\033[0m'

REPO_DEFAULT="PersianGulf00/NEXGUARD"
BRANCH_DEFAULT="main"
INSTALL_DIR="${NEXA_DIR:-/opt/nexa}"
DOMAIN="${NEXA_DOMAIN:-}"
EMAIL="${NEXA_EMAIL:-}"
REF="${NEXA_REF:-}"
REPO="${NEXA_REPO:-}"
NO_HTTPS=0
UNINSTALL=0
ASSUME_YES=0

log()  { printf '%s\n' "$*"; }
info() { printf '  %s%s%s\n' "$C_DIM" "$*" "$C_RESET"; }
ok()   { printf '  %s✓%s %s\n' "$C_MINT" "$C_RESET" "$*"; }
warn() { printf '  %s!%s %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
step() { printf '\n%s▸%s %s%s%s\n' "$C_AZURE" "$C_RESET" "$C_BOLD" "$*" "$C_RESET"; }
die()  { printf '\n  %s✗%s %s\n\n' "$C_RED" "$C_RESET" "$*" >&2; exit 1; }

banner() {
  printf '\n%s\n' "$C_AZURE"
  cat <<'ASCII'
    _   _ _____ __  __   _
   | \ | | ____|\ \/ /  / \
   |  \| |  _|   \  /  / _ \
   | |\  | |___  /  \ / ___ \
   |_| \_|_____|/_/\_\_/   \_\
ASCII
  printf '%s' "$C_RESET"
  printf '   %sconfig intelligence · automatic installer%s\n' "$C_DIM" "$C_RESET"
}

usage() {
  banner
  cat <<EOF

  Usage:
    curl -fsSL <install.sh-url> | sudo bash -s -- --domain analyze.example.com
    sudo bash install.sh [options]

  Options:
    --domain HOST     public host name pointing to this server (required for HTTPS)
    --email ADDRESS   Let's Encrypt contact address (recommended)
    --dir PATH        install directory                (default /opt/nexa)
    --ref REF         git branch or tag to install     (default main)
    --repo OWNER/NAME repository to clone              (default ${REPO_DEFAULT})
    --no-https        run behind plain HTTP on port 80 (no certificate)
    --uninstall       stop everything and remove the installation
    -y, --yes         never ask questions
    --help            show this message

  Environment equivalents:
    NEXA_DOMAIN, NEXA_EMAIL, NEXA_DIR, NEXA_REF, NEXA_REPO

EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --domain) DOMAIN="${2:?}"; shift 2 ;;
    --email) EMAIL="${2:?}"; shift 2 ;;
    --dir) INSTALL_DIR="${2:?}"; shift 2 ;;
    --ref) REF="${2:?}"; shift 2 ;;
    --repo) REPO="${2:?}"; shift 2 ;;
    --no-https) NO_HTTPS=1; shift ;;
    --uninstall) UNINSTALL=1; shift ;;
    -y|--yes) ASSUME_YES=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
done

[[ "$(id -u)" -eq 0 ]] || die "run as root: sudo bash install.sh"

detect_compose() {
  COMPOSE=""
  if docker compose version >/dev/null 2>&1; then
    COMPOSE="docker compose"
  elif command -v docker-compose >/dev/null 2>&1; then
    COMPOSE="docker-compose"
  fi
}

install_docker() {
  if command -v docker >/dev/null 2>&1; then
    ok "Docker already installed"
  else
    info "installing Docker…"
    if command -v apt-get >/dev/null 2>&1; then
      apt-get update -qq && apt-get install -y -qq ca-certificates curl git >/dev/null
    elif command -v dnf >/dev/null 2>&1; then
      dnf install -y -q curl ca-certificates git >/dev/null
    elif command -v yum >/dev/null 2>&1; then
      yum install -y -q curl ca-certificates git >/dev/null
    fi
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
  [[ -n "$COMPOSE" ]] || die "docker compose plugin is not available"
  ok "Docker ready"
}

# --------------------------------------------------------------- uninstall ---
if [[ "$UNINSTALL" -eq 1 ]]; then
  banner
  step "Removing NEXA from $INSTALL_DIR"
  detect_compose
  if [[ -n "$COMPOSE" && -d "$INSTALL_DIR" && -f "$INSTALL_DIR/docker-compose.yml" ]]; then
    ( cd "$INSTALL_DIR" && $COMPOSE down --remove-orphans --volumes ) || true
  fi
  rm -rf "$INSTALL_DIR"
  ok "removed $INSTALL_DIR (certificates included)"
  exit 0
fi

# ------------------------------------------------------------------ domain ---
banner
if [[ -z "$DOMAIN" ]]; then
  if [[ -t 0 && "$ASSUME_YES" -eq 0 ]]; then
    printf '\n  %sدامنه‌ای که به این سرور وصل است را وارد کنید (مثلاً analyze.example.com):%s ' "$C_BOLD" "$C_RESET"
    read -r DOMAIN
  fi
fi
[[ -n "$DOMAIN" ]] || die "a domain is required: rerun with --domain analyze.example.com (or --no-https)"
DOMAIN="${DOMAIN#http://}"; DOMAIN="${DOMAIN#https://}"; DOMAIN="${DOMAIN%%/*}"
PUBLIC_SCHEME="https"
[[ "$NO_HTTPS" -eq 1 ]] && PUBLIC_SCHEME="http"

# ------------------------------------------------------------- preflight ---
step "Preflight"
install_docker
command -v curl >/dev/null 2>&1 || die "curl is required"

SRC_DIR="$INSTALL_DIR"
if [[ -f "./install.sh" && -f "./docker-compose.yml" ]]; then
  SRC_DIR="$(pwd)"
  ok "installing from local source: $SRC_DIR"
else
  step "Fetching source"
  REPO_URL="https://github.com/${REPO:-$REPO_DEFAULT}.git"
  BRANCH="${REF:-$BRANCH_DEFAULT}"
  if [[ -d "$INSTALL_DIR/.git" ]]; then
    info "existing checkout found, pulling latest…"
    if ( cd "$INSTALL_DIR" && git fetch --depth 1 origin "$BRANCH" >/dev/null 2>&1 && git reset --hard "origin/$BRANCH" >/dev/null 2>&1 ); then
      ok "updated to origin/$BRANCH"
    else
      warn "could not fast-forward, keeping the current checkout"
    fi
  else
    mkdir -p "$(dirname "$INSTALL_DIR")"
    git clone --depth 1 --branch "$BRANCH" "$REPO_URL" "$INSTALL_DIR" \
      || die "git clone failed for $REPO_URL"
    ok "source cloned into $INSTALL_DIR"
  fi
  [[ -f "$INSTALL_DIR/docker-compose.yml" ]] || die "source checkout looks incomplete (no docker-compose.yml)"
fi

[[ "$SRC_DIR" == "$INSTALL_DIR" ]] || info "note: the service will keep running from $SRC_DIR"

# ------------------------------------------------------------------- ports ---
step "Checking ports 80/443"
busy_ports=""
for p in 80 443; do
  if command -v ss >/dev/null 2>&1 && ss -ltnH 2>/dev/null | awk '{print $4}' | grep -qE "[:.]${p}$"; then
    busy_ports="$busy_ports $p"
  fi
done
if [[ -n "$busy_ports" ]]; then
  if ( cd "$SRC_DIR" && $COMPOSE ps -q 2>/dev/null | grep -q . ); then
    ok "an existing NEXA stack owns these ports — updating in place"
  else
    warn "port(s)$busy_ports already in use by another service"
    info "stop it (nginx/apache) or run behind a proxy, then rerun"
  fi
else
  ok "ports 80 and 443 are free"
fi

if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -qi "status: active"; then
  ufw allow 80/tcp >/dev/null 2>&1 || true
  ufw allow 443/tcp >/dev/null 2>&1 || true
  ufw allow 443/udp >/dev/null 2>&1 || true
  ok "ufw: opened 80/tcp and 443/tcp+udp"
fi
if command -v firewall-cmd >/dev/null 2>&1 && firewall-cmd --state >/dev/null 2>&1; then
  firewall-cmd -q --permanent --add-service=http >/dev/null 2>&1 || true
  firewall-cmd -q --permanent --add-service=https >/dev/null 2>&1 || true
  firewall-cmd -q --reload >/dev/null 2>&1 || true
  ok "firewalld: opened http/https"
fi

# -------------------------------------------------------------------- env ----
step "Writing configuration"
cd "$SRC_DIR"
DOMAIN_ENV="$DOMAIN"
if [[ "$NO_HTTPS" -eq 1 ]]; then
  DOMAIN_ENV="http://${DOMAIN}"   # Caddy treats an http:// site address as plain HTTP
fi
{
  printf 'DOMAIN=%s\n' "$DOMAIN_ENV"
  printf 'ACME_EMAIL=%s\n' "$EMAIL"
  printf 'TZ=%s\n' "${TZ:-UTC}"
} > .env
chmod 600 .env
ok ".env written (domain: $DOMAIN)"

# ------------------------------------------------------------------- build ---
step "Building images (first run takes a few minutes)"
( cd "$SRC_DIR" && $COMPOSE build ) || die "image build failed — see the output above"
step "Starting services"
( cd "$SRC_DIR" && $COMPOSE up -d --remove-orphans ) || die "could not start the stack"

# ------------------------------------------------------------------ health ---
HEALTH_HOST="$DOMAIN"
step "Waiting for $PUBLIC_SCHEME://$DOMAIN/api/health"
READY=0
for i in $(seq 1 60); do
  if curl -fsSk --max-time 5 "${PUBLIC_SCHEME}://${HEALTH_HOST}/api/health" >/dev/null 2>&1; then
    READY=1
    break
  fi
  sleep 3
  [[ $((i % 8)) -eq 0 ]] && info "still starting… ($((i * 3))s) — certificate issuance can take a moment"
done

if [[ "$READY" -ne 1 ]]; then
  warn "the service did not answer in time"
  info "check the logs:  cd $SRC_DIR && $COMPOSE logs -n 80"
  info "common cause: DNS for $DOMAIN does not point to this server's IP yet"
else
  ok "application is healthy"
  ENGINE="$(curl -fsSk --max-time 5 "${PUBLIC_SCHEME}://${HEALTH_HOST}/api/health" | sed -n 's/.*"engine_ready":\(true\|false\).*/\1/p')"
  if [[ "$ENGINE" == "false" ]]; then
    warn "the test engine (sing-box) is not visible inside the app container"
    info "rebuild with:  cd $SRC_DIR && $COMPOSE build --no-cache app"
  else
    ok "test engine online"
  fi
fi

# ----------------------------------------------------------------- summary ---
printf '\n%s══════════════════════════════════════════════════════════════%s\n' "$C_MINT" "$C_RESET"
printf ' %sNEXA is live%s\n' "$C_BOLD" "$C_RESET"
printf '%s══════════════════════════════════════════════════════════════%s\n' "$C_MINT" "$C_RESET"
printf '  url        %s%s://%s%s\n' "$C_AZURE" "$PUBLIC_SCHEME" "$DOMAIN" "$C_RESET"
printf '  api docs   %s%s://%s/api/docs%s\n' "$C_AZURE" "$PUBLIC_SCHEME" "$DOMAIN" "$C_RESET"
printf '  directory  %s\n' "$SRC_DIR"
printf '\n  %slifecycle%s\n' "$C_DIM" "$C_RESET"
printf '    cd %s && %s ps        # status\n' "$SRC_DIR" "$COMPOSE"
printf '    cd %s && %s logs -f   # live logs\n' "$SRC_DIR" "$COMPOSE"
printf '    cd %s && git pull && %s up -d --build   # update\n' "$SRC_DIR" "$COMPOSE"
printf '%s══════════════════════════════════════════════════════════════%s\n\n' "$C_MINT" "$C_RESET"
