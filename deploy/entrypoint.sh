#!/bin/sh
# Two things are injected at start-up instead of being hardcoded in the Caddyfile:
#   #EMAIL# - Caddy's global "email" option takes exactly one argument, so an empty
#             ACME_EMAIL used to abort the whole configuration.
#   #TLS#   - a static certificate (Cloudflare origin cert / any PEM) replaces ACME
#             entirely, which is the way to go when outbound to Let's Encrypt is blocked.
set -e

CONFIG=/etc/caddy/Caddyfile

# ---------------------------------------------------------------- ACME e-mail
if [ -n "${ACME_EMAIL:-}" ] && [ -w "$CONFIG" ]; then
	case "$ACME_EMAIL" in
		*"|"*|*"&"*|*"\\"*) echo "nexa: ignoring ACME_EMAIL (unsupported characters)" >&2 ;;
		*@*.*) sed -i "s|#EMAIL#|email ${ACME_EMAIL}|" "$CONFIG" ;;
		*) echo "nexa: ignoring invalid ACME_EMAIL" >&2 ;;
	esac
fi
grep -q '#EMAIL#' "$CONFIG" 2>/dev/null && sed -i 's|#EMAIL#|# no ACME account e-mail configured|' "$CONFIG" || true

# ------------------------------------------------------------- static certs
if [ -n "${TLS_CERT:-}" ] && [ -n "${TLS_KEY:-}" ] && [ -r "$TLS_CERT" ] && [ -r "$TLS_KEY" ] && [ -w "$CONFIG" ]; then
	sed -i "s|#TLS#|tls ${TLS_CERT} ${TLS_KEY}|" "$CONFIG"
	echo "nexa: using static certificate ${TLS_CERT} (ACME disabled for this site)" >&2
else
	[ -n "${TLS_CERT:-}" ] && echo "nexa: TLS_CERT set but not readable, falling back to ACME" >&2
fi
grep -q '#TLS#' "$CONFIG" 2>/dev/null && sed -i 's|#TLS#|# certificate obtained automatically (ACME)|' "$CONFIG" || true

# --------------------------------------------------------------- ACME CA
if [ -n "${ACME_CA:-}" ] && [ -w "$CONFIG" ]; then
	case "$ACME_CA" in
		http*) sed -i "s|#CA#|acme_ca ${ACME_CA}|" "$CONFIG" ;;
		*) echo "nexa: ignoring invalid ACME_CA" >&2 ;;
	esac
fi
grep -q '#CA#' "$CONFIG" 2>/dev/null && sed -i 's|#CA#|# default ACME CA (Let'"'"'s Encrypt)|' "$CONFIG" || true

[ -n "${DOMAIN:-}" ] && echo "nexa: serving ${DOMAIN}" >&2

exec caddy run --config "$CONFIG" --adapter caddyfile
