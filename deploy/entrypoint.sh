#!/bin/sh
# Caddy's global "email" option takes exactly one argument, so an empty
# ACME_EMAIL used to abort the whole configuration. The line is injected only
# when a valid address is provided; otherwise it stays a comment.
set -e

CONFIG=/etc/caddy/Caddyfile

if [ -n "${ACME_EMAIL:-}" ] && [ -w "$CONFIG" ]; then
	case "$ACME_EMAIL" in
		*"|"*|*"&"*|*"\\"*) echo "nexa: ignoring ACME_EMAIL (unsupported characters)" >&2 ;;
		*@*.*) sed -i "s|#EMAIL#|email ${ACME_EMAIL}|" "$CONFIG" ;;
		*) echo "nexa: ignoring invalid ACME_EMAIL" >&2 ;;
	esac
fi

if grep -q '#EMAIL#' "$CONFIG" 2>/dev/null; then
	sed -i 's|#EMAIL#|# no ACME account e-mail configured|' "$CONFIG" || true
fi

if [ -n "${DOMAIN:-}" ]; then
	echo "nexa: serving ${DOMAIN}" >&2
fi

exec caddy run --config "$CONFIG" --adapter caddyfile
