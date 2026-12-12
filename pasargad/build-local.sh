#!/usr/bin/env bash
# Build the Pasargad panel image from this source and tag it as pasarguard/panel:latest.
#
# Run this BEFORE the official PasarGuard installer:
#   sudo bash build-local.sh
#   sudo bash pasarguard.sh install          # official installer, unchanged
#
# The official installer uses pasarguard/panel:latest and does not pull it again when it
# already exists locally, so the panel runs this source instead of the Docker Hub image.
# `pasarguard update` pulls the official image again and replaces this build.

set -Eeuo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "Run as root: sudo bash build-local.sh" >&2
    exit 1
fi

if ! command -v docker >/dev/null 2>&1; then
    echo "Docker is required. Install Docker first (https://get.docker.com)." >&2
    exit 1
fi

cd "$(dirname "${BASH_SOURCE[0]}")"

echo "[*] Building the dashboard from source..."
docker run --rm -v "$PWD/dashboard:/app" -w /app oven/bun:1 sh -c \
    'bun install --frozen-lockfile && VITE_BASE_API=/ bun run build && cp build/index.html build/404.html'
if [ ! -f dashboard/build/index.html ]; then
    echo "Dashboard build did not produce dashboard/build/index.html" >&2
    exit 1
fi

echo "[*] Building the panel image from source..."
docker build -t pasargad-local:latest .
docker tag pasargad-local:latest pasarguard/panel:latest

echo "[+] Done. pasarguard/panel:latest now points to this source."
echo "    Next: sudo bash pasarguard.sh install"
