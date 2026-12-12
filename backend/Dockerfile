# sing-box ships as a static binary; borrow it from the upstream image
FROM ghcr.io/sagernet/sing-box:latest AS engine

FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    SINGBOX_BIN=/usr/local/bin/sing-box

# ca-certificates are usually already in the python slim base - only touch apt when
# they are missing, and never let a flaky mirror break the whole build:
#   * ForceIPv4       -> servers with a dead IPv6 route no longer hang on apt
#   * Acquire::Retries -> transient mirror hiccups are retried
#   * APT_MIRROR      -> point at a closer/allow-listed Debian mirror when needed
ARG APT_MIRROR=""
RUN set -eux; \
    if [ -n "$APT_MIRROR" ]; then \
        for f in /etc/apt/sources.list /etc/apt/sources.list.d/*.sources; do \
            [ -f "$f" ] && sed -i "s|deb.debian.org|${APT_MIRROR}|g" "$f" || true; \
        done; \
    fi; \
    if [ ! -f /etc/ssl/certs/ca-certificates.crt ]; then \
        ok=0; \
        for attempt in 1 2 3; do \
            apt-get update -o Acquire::Retries=5 -o Acquire::ForceIPv4=true -o Acquire::http::Timeout=25 \
                && apt-get install -y --no-install-recommends ca-certificates \
                && ok=1 && break; \
            echo "apt attempt $attempt failed, retrying…"; sleep 3; \
        done; \
        rm -rf /var/lib/apt/lists/*; \
        [ "$ok" = "1" ]; \
    fi; \
    test -f /etc/ssl/certs/ca-certificates.crt

COPY --from=engine /usr/local/bin/sing-box /usr/local/bin/sing-box

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir --retries 5 --timeout 60 -r requirements.txt

COPY app ./app

EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s --start-period=15s \
  CMD python -c "import urllib.request;urllib.request.urlopen('http://127.0.0.1:8000/api/health',timeout=4)"

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--workers", "1", "--proxy-headers", "--forwarded-allow-ips", "*"]
