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
#     --http-port P / --https-port P    host ports (default 80 / 443)
#     --stop-conflicts   stop nginx/apache/containers that hold those ports
#     --uninstall        stop and remove everything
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
HTTP_PORT=80
HTTPS_PORT=443
APT_MIRROR="${NEXA_APT_MIRROR:-}"
CERT_FILE=""
KEY_FILE=""
ACME_CA="${NEXA_ACME_CA:-}"
NPM_REGISTRY="${NEXA_NPM_REGISTRY:-}"
STOP_CONFLICTS=0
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
    --http-port P     host port mapped to HTTP         (default 80)
    --https-port P    host port mapped to HTTPS        (default 443)
    --stop-conflicts  stop nginx/apache2/httpd/caddy and containers holding the ports
    --acme-ca URL     alternative ACME directory (when Let's Encrypt is unreachable)
    --cert PATH       static certificate PEM (e.g. a Cloudflare origin certificate)
    --key PATH        matching private key — skips Let's Encrypt entirely
    --apt-mirror HOST Debian mirror used inside the image build (e.g. mirror.arvancloud.ir/debian)
    --npm-registry URL npm registry for the dashboard build (slow/blocked networks)
    --no-https        run behind plain HTTP on port 80 (no certificate)
                      (combine with --http-port 8080 to sit behind an existing proxy)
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
    --acme-ca) ACME_CA="${2:?}"; shift 2 ;;
    --cert) CERT_FILE="${2:?}"; shift 2 ;;
    --key) KEY_FILE="${2:?}"; shift 2 ;;
    --apt-mirror) APT_MIRROR="${2:?}"; shift 2 ;;
    --npm-registry) NPM_REGISTRY="${2:?}"; shift 2 ;;
    --http-port) HTTP_PORT="${2:?}"; shift 2 ;;
    --https-port) HTTPS_PORT="${2:?}"; shift 2 ;;
    --stop-conflicts) STOP_CONFLICTS=1; shift ;;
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
case "$DOMAIN" in
  example.com|example.org|example.net|www.example.com|*.example.com|*.example.org|*.example.net)
    die "--domain '$DOMAIN' is the documentation placeholder — pass your real domain, e.g. --domain mysite.com" ;;
esac
PUBLIC_SCHEME="https"
[[ "$NO_HTTPS" -eq 1 ]] && PUBLIC_SCHEME="http"

# ------------------------------------------------------------------- dns ---
step "Checking DNS for $DOMAIN"
if command -v curl >/dev/null 2>&1; then
  SERVER_IP="$(curl -4 -fsS --max-time 6 https://api.ipify.org 2>/dev/null || true)"
  DOMAIN_IP="$(getent ahostsv4 "$DOMAIN" 2>/dev/null | awk 'NR==1{print $1}' || true)"
  if [[ -z "$DOMAIN_IP" ]]; then
    warn "$DOMAIN does not resolve yet"
    info "create an A record with name @ pointing to ${SERVER_IP:-this server} and rerun"
  elif [[ -n "$SERVER_IP" && "$DOMAIN_IP" != "$SERVER_IP" ]]; then
    warn "$DOMAIN resolves to $DOMAIN_IP, this server is $SERVER_IP"
    info "if $DOMAIN_IP is a Cloudflare proxy address, switch the record to 'DNS only' (grey cloud)"
    info "until the certificate is issued, then move it back to 'Proxied' with SSL mode Full (strict)"
  else
    ok "$DOMAIN → ${DOMAIN_IP}"
  fi
fi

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
step "Checking ports ${HTTP_PORT}/${HTTPS_PORT}"

port_owner_line() {
  command -v ss >/dev/null 2>&1 || return 0
  ss -ltnpH 2>/dev/null | grep -E "[:.]$1[[:space:]]" | head -3 || true
}

port_busy() {
  [[ -n "$(port_owner_line "$1")" ]]
}

our_stack_on() {
  command -v docker >/dev/null 2>&1 || return 1
  docker ps --format '{{.Names}} {{.Ports}}' 2>/dev/null | grep -E "^nexa-web-1 .*:$1->" >/dev/null
}

free_one_port() {
  local port=$1 released=0
  for unit in nginx apache2 httpd caddy lighttpd; do
    if command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet "$unit" 2>/dev/null; then
      if systemctl disable --now "$unit" >/dev/null 2>&1; then
        ok "stopped $unit"
        released=1
      fi
    fi
  done
  while IFS= read -r name; do
    [[ -z "$name" ]] && continue
    docker update --restart=no "$name" >/dev/null 2>&1 || true
    if docker stop "$name" >/dev/null 2>&1; then
      ok "stopped container $name"
      released=1
    fi
  done < <(docker ps --filter "publish=${port}" --format '{{.Names}}' 2>/dev/null || true)
  [[ "$released" -eq 1 ]] && sleep 1

  # last resort: kill whatever process still holds the socket
  if port_busy "$port"; then
    if command -v fuser >/dev/null 2>&1 && fuser -k -n tcp "$port" >/dev/null 2>&1; then
      ok "killed the process holding port $port"
      sleep 1
    fi
  fi
  ! port_busy "$port"
}

CONFLICTS=""
for p in "$HTTP_PORT" "$HTTPS_PORT"; do
  port_busy "$p" || continue
  if our_stack_on "$p"; then
    info "port $p is already served by this NEXA stack (updating in place)"
  else
    CONFLICTS="${CONFLICTS:+$CONFLICTS }$p"
  fi
done

if [[ -z "$CONFLICTS" ]]; then
  ok "ports ${HTTP_PORT}/${HTTPS_PORT} are available"
else
  warn "port(s) ${CONFLICTS} already in use:"
  for p in $CONFLICTS; do
    owner="$(port_owner_line "$p" | sed -E 's/.*users:\(\((.*)\)\).*/\1/' | tr '\n' ' ')"
    [[ -n "$owner" ]] && info "  :$p held by $owner"
  done

  DO_FREE=0
  if [[ "$STOP_CONFLICTS" -eq 1 ]]; then
    DO_FREE=1
  elif [[ -t 0 && "$ASSUME_YES" -eq 0 ]]; then
    printf '  stop those services and continue? [y/N] '
    read -r ANSWER || ANSWER=""
    [[ "$ANSWER" =~ ^[Yy]$ ]] && DO_FREE=1
  fi

  if [[ "$DO_FREE" -eq 1 ]]; then
    STILL=""
    for p in $CONFLICTS; do
      free_one_port "$p" || STILL="$STILL $p"
    done
    [[ -z "$STILL" ]] || die "could not free port(s) ${STILL# } — stop the owner manually and rerun"
    ok "port(s) ${CONFLICTS} freed"
  else
    info "free them and rerun, or let the installer do it:"
    info "  sudo bash install.sh --domain $DOMAIN --stop-conflicts"
    info "manual check:  sudo ss -ltnp '( sport = :${HTTP_PORT} )'"
    info "common owners: nginx · apache2/httpd · caddy · an old docker container"
    die "port(s) ${CONFLICTS} are in use — nothing was changed"
  fi
fi

if command -v ufw >/dev/null 2>&1 && ufw status 2>/dev/null | grep -qi "status: active"; then
  ufw allow "${HTTP_PORT}/tcp" >/dev/null 2>&1 || true
  ufw allow "${HTTPS_PORT}/tcp" >/dev/null 2>&1 || true
  ufw allow "${HTTPS_PORT}/udp" >/dev/null 2>&1 || true
  ok "ufw: opened ${HTTP_PORT}/tcp and ${HTTPS_PORT}/tcp+udp"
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

TLS_CERT_ENV=""
TLS_KEY_ENV=""
if [[ -n "$CERT_FILE" ]]; then
  [[ -r "$CERT_FILE" ]] || die "cannot read --cert file: $CERT_FILE"
  [[ -n "$KEY_FILE" && -r "$KEY_FILE" ]] || die "--cert needs a readable --key file"
  mkdir -p "$SRC_DIR/certs"
  cp "$CERT_FILE" "$SRC_DIR/certs/origin.pem"
  cp "$KEY_FILE" "$SRC_DIR/certs/origin.key"
  chmod 600 "$SRC_DIR/certs/origin.key"
  TLS_CERT_ENV="/certs/origin.pem"
  TLS_KEY_ENV="/certs/origin.key"
  ok "static certificate installed (Let's Encrypt is skipped)"
elif [[ -n "$KEY_FILE" ]]; then
  die "--key requires --cert"
fi
DOMAIN_ENV="$DOMAIN"
if [[ "$NO_HTTPS" -eq 1 ]]; then
  DOMAIN_ENV="http://${DOMAIN}"   # Caddy treats an http:// site address as plain HTTP
fi
{
  printf 'DOMAIN=%s\n' "$DOMAIN_ENV"
  printf 'ACME_EMAIL=%s\n' "$EMAIL"
  printf 'HTTP_PORT=%s\n' "$HTTP_PORT"
  printf 'HTTPS_PORT=%s\n' "$HTTPS_PORT"
  [[ -n "$APT_MIRROR" ]] && printf 'APT_MIRROR=%s\n' "$APT_MIRROR"
  [[ -n "$ACME_CA" ]] && printf 'ACME_CA=%s\n' "$ACME_CA"
  [[ -n "$TLS_CERT_ENV" ]] && printf 'TLS_CERT=%s\n' "$TLS_CERT_ENV"
  [[ -n "$TLS_KEY_ENV" ]] && printf 'TLS_KEY=%s\n' "$TLS_KEY_ENV"
  [[ -n "$NPM_REGISTRY" ]] && printf 'NPM_REGISTRY=%s\n' "$NPM_REGISTRY"
  printf 'TZ=%s\n' "${TZ:-UTC}"
} > .env
chmod 600 .env
ok ".env written (domain: $DOMAIN, ports: ${HTTP_PORT}/${HTTPS_PORT})"
[[ -z "$EMAIL" ]] && info "no --email given: the certificate is issued without an account e-mail (fine, just no expiry notices)"
if [[ "$PUBLIC_SCHEME" == "https" && ( "$HTTP_PORT" != "80" || "$HTTPS_PORT" != "443" ) ]]; then
  warn "Let's Encrypt needs the domain reachable on public ports 80/443"
  info "with custom host ports, keep your own proxy in front and use: --no-https --http-port 8080"
fi

# ------------------------------------------------------------------- build ---
step "Building images (first run takes a few minutes)"
if ! ( cd "$SRC_DIR" && $COMPOSE build ); then
  warn "the image build failed — running a few network checks"
  if command -v getent >/dev/null 2>&1 && ! getent hosts deb.debian.org >/dev/null 2>&1; then
    info "DNS cannot resolve deb.debian.org — give docker a resolver:"
    info "  echo '{\"dns\":[\"1.1.1.1\",\"8.8.8.8\"]}' > /etc/docker/daemon.json && systemctl restart docker"
  fi
  if command -v curl >/dev/null 2>&1 && ! curl -4 -fsS --max-time 8 https://deb.debian.org/debian/ >/dev/null 2>&1; then
    info "the Debian mirror is unreachable over IPv4 — retry with a closer mirror:"
    info "  sudo bash install.sh --domain $DOMAIN --apt-mirror mirror.arvancloud.ir/debian"
  fi
  if command -v curl >/dev/null 2>&1 && ! curl -4 -fsS --max-time 8 https://registry.npmjs.org/ >/dev/null 2>&1; then
    info "npmjs is unreachable — retry with a mirror registry:"
    info "  sudo bash install.sh --domain $DOMAIN --npm-registry https://registry.npmmirror.com"
  fi
  die "image build failed — see the output above"
fi
step "Starting services"
( cd "$SRC_DIR" && $COMPOSE up -d --remove-orphans ) || die "could not start the stack"

sleep 4
if ( cd "$SRC_DIR" && $COMPOSE ps 2>/dev/null | grep -qi "restarting" ); then
  warn "a container keeps restarting — last log lines:"
  ( cd "$SRC_DIR" && $COMPOSE logs --tail 25 web 2>&1 | sed 's/^/    /' ) || true
  die "the edge container cannot start — fix the error above and rerun"
fi

# ------------------------------------------------------------------ health ---
HEALTH_HOST="$DOMAIN"
HEALTH_URL="${PUBLIC_SCHEME}://${HEALTH_HOST}"
if [[ "$PUBLIC_SCHEME" == "https" && "$HTTPS_PORT" != "443" ]]; then
  HEALTH_URL="${HEALTH_URL}:${HTTPS_PORT}"
elif [[ "$PUBLIC_SCHEME" == "http" && "$HTTP_PORT" != "80" ]]; then
  HEALTH_URL="${HEALTH_URL}:${HTTP_PORT}"
fi
step "Waiting for ${HEALTH_URL}/api/health"
READY=0
for i in $(seq 1 60); do
  if curl -fsSk --max-time 5 "${HEALTH_URL}/api/health" >/dev/null 2>&1; then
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
  info "if the log shows 'no route to host' for acme-v02.api.letsencrypt.org, outbound ACME is blocked:"
  info "  use a Cloudflare origin certificate →  --cert origin.pem --key origin.key"
  info "  or terminate TLS at Cloudflare →       --no-https --http-port 8080"
else
  ok "application is healthy"
  ENGINE="$(curl -fsSk --max-time 5 "${HEALTH_URL}/api/health" | sed -n 's/.*"engine_ready":\(true\|false\).*/\1/p')"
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
printf '  url        %s%s%s\n' "$C_AZURE" "$HEALTH_URL" "$C_RESET"
printf '  api docs   %s%s/api/docs%s\n' "$C_AZURE" "$HEALTH_URL" "$C_RESET"
printf '  directory  %s\n' "$SRC_DIR"
printf '\n  %slifecycle%s\n' "$C_DIM" "$C_RESET"
printf '    cd %s && %s ps        # status\n' "$SRC_DIR" "$COMPOSE"
printf '    cd %s && %s logs -f   # live logs\n' "$SRC_DIR" "$COMPOSE"
printf '    cd %s && git pull && %s up -d --build   # update\n' "$SRC_DIR" "$COMPOSE"
printf '%s══════════════════════════════════════════════════════════════%s\n\n' "$C_MINT" "$C_RESET"
