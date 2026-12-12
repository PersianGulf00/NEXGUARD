# sing-box ships as a static binary; borrow it from the upstream image
FROM ghcr.io/sagernet/sing-box:latest AS engine

FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    SINGBOX_BIN=/usr/local/bin/sing-box

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl tzdata \
    && rm -rf /var/lib/apt/lists/*

COPY --from=engine /usr/local/bin/sing-box /usr/local/bin/sing-box

# CA bundle used inside the tunnel
RUN curl -fsSL https://curl.se/ca/cacert.pem -o /usr/local/share/ca-certificates/nexa-ca.crt || true

WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY app ./app

EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s --start-period=15s \
  CMD python -c "import urllib.request;urllib.request.urlopen('http://127.0.0.1:8000/api/health',timeout=4)"

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--workers", "1", "--proxy-headers", "--forwarded-allow-ips", "*"]
