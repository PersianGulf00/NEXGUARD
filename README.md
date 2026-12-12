# NEXA · Config Intelligence

A self-hosted quality-analysis platform for proxy configurations. Paste share links (or a whole
subscription URL) and NEXA brings up a **real tunnel** for each one, measures it end to end, and
returns a ranked, scored report.

No guessing, no "ping only": every number is measured through the actual protocol stack
(sing-box), from the server that runs the panel.

```
paste links  →  parse  →  sing-box tunnel per config  →  measure  →  score S…D  →  ranked report
```

## What is measured

| Metric | How |
| --- | --- |
| Tunnel latency | 3 HTTPS round-trips through the live proxy (`/cdn-cgi` probe) |
| Jitter / packet loss | standard deviation and failure ratio of those round-trips |
| Download throughput | real transfer from `speed.cloudflare.com` through the tunnel (1–50 MB, configurable) |
| TTFB | time to first byte inside the tunnel |
| TLS | handshake time, version, cipher, ALPN, issuer, certificate expiry in days |
| Reality / uTLS | fingerprint and public-key requirements are carried into the tunnel |
| CDN | Cloudflare range + ASN detection for the entry point |
| Exit location | `cdn-cgi/trace` through the tunnel → exit IP, country, colo, WARP |
| Entry server | IP, ASN, ISP, geo of the resolved endpoint, direct TCP RTT |
| DNS | resolution time and addresses for the SNI/host |

The final **score (0–100)** mixes latency (32%), throughput (26%), stability (18%), TLS health (14%)
and exit reachability (10%); grades run **S / A / B / C / D**.

Supported schemes: `vmess://`, `vless://` (incl. Reality, uTLS), `trojan://`, `ss://`
(incl. `v2ray-plugin`, `obfs-local`), `hysteria2://`, `hy2://`, `tuic://`.
Subscriptions are accepted as base64 blobs, plain newline lists, or JSON (`outbounds`/`configs`).

## Install (one command, domain + free HTTPS)

Point an `A` record (and `AAAA` if you use IPv6) at the server, then:

```bash
curl -fsSL https://raw.githubusercontent.com/PersianGulf00/NEXGUARD/main/install.sh \
  | sudo bash -s -- --domain analyze.example.com --email you@example.com
```

The installer installs Docker, clones the repo into `/opt/nexa`, builds the API image (with the
sing-box engine) and the edge image, starts both behind Caddy, then waits for a valid certificate on
`https://<domain>` and prints the URL. Ports 80/443 are opened automatically when `ufw` / `firewalld`
are active.

### Flags

| Flag | Meaning |
| --- | --- |
| `--domain HOST` | public host name (required, no protocol) |
| `--email ADDRESS` | Let's Encrypt contact (recommended) |
| `--dir PATH` | install directory (default `/opt/nexa`) |
| `--ref REF` | branch or tag to install (default `main`) |
| `--http-port P` | host port mapped to HTTP (default 80) |
| `--https-port P` | host port mapped to HTTPS (default 443) |
| `--stop-conflicts` | stop nginx/apache2/httpd/caddy and containers that hold those ports |
| `--cert PATH` / `--key PATH` | static certificate (Cloudflare origin cert) — skips ACME |
| `--acme-ca URL` | alternative ACME directory |
| `--apt-mirror HOST` | Debian mirror for the image build (e.g. `mirror.arvancloud.ir/debian`) |
| `--npm-registry URL` | npm registry for the dashboard build |
| `--no-https` | serve plain HTTP on port 80 (no certificate) |
| `--uninstall` | stop and remove everything, including certificates |
| `--help` | full usage |

Update later with:

```bash
cd /opt/nexa && git pull && docker compose up -d --build
```

## Troubleshooting

**`failed to bind host port 0.0.0.0:80/tcp: address already in use`** — another web server owns port 80.

```bash
sudo ss -ltnp '( sport = :80 )'      # who holds the port
sudo bash install.sh --domain <your-domain> --stop-conflicts   # let the installer free it
```

or free it by hand, then simply start the stack again (images are already built):

```bash
sudo systemctl disable --now nginx        # or apache2 / httpd / caddy
cd /opt/nexa && docker compose up -d
```

Prefer keeping your existing web server? Run NEXA on a private port behind it:

```bash
curl -fsSL .../install.sh | sudo bash -s -- --domain <your-domain> --no-https --http-port 8080
# then in your own server block:  proxy_pass http://127.0.0.1:8080;
```

**Build fails at `apt-get update … exit code 100`** — the base image could not reach the Debian
mirror (dead IPv6 route, blocked mirror, or docker's DNS). The image now forces IPv4 and retries, and
only touches apt when `ca-certificates` is really missing. If your server still can't reach the
default mirror:

```bash
curl -fsSL .../install.sh | sudo bash -s -- --domain example.com \
  --apt-mirror mirror.arvancloud.ir/debian          # or another reachable mirror
```

Blocked npm? add `--npm-registry https://registry.npmmirror.com`. Broken DNS inside the build?
`echo '{"dns":["1.1.1.1","8.8.8.8"]}' | sudo tee /etc/docker/daemon.json && sudo systemctl restart docker`
(builds already run with host networking, so this is rarely needed).

**`could not start the stack`** — inspect the logs: `cd /opt/nexa && docker compose logs -n 80`.

**The installer waits for `https://example.com/api/health` forever** — the domain placeholder was passed
literally. `example.com` is not yours, so no certificate can be issued. Re-run with your real host, or fix
the existing install:

```bash
cd /opt/nexa && sed -i 's|^DOMAIN=.*|DOMAIN=mysite.com|' .env && docker compose up -d --force-recreate
```

(The installer now rejects `example.com/.org/.net` and prints a DNS check for the domain it is about to use.)

**`nexa-web-1` restarts in a loop, `docker compose logs web` shows `email: wrong argument count`** —
an empty `ACME_EMAIL` used to break Caddy's global block. Fixed (the address is now injected only when
valid); on an older checkout either set `ACME_EMAIL=you@yourdomain.com` in `.env` and
`docker compose up -d --force-recreate web`, or pull and rebuild.

**`no route to host` for `acme-v02.api.letsencrypt.org`** — outbound ACME is blocked by the provider
(common on filtered hosting). NEXA does not need Let's Encrypt: two supported ways out.

*Recommended — Cloudflare origin certificate (Full strict):*

1. Cloudflare → **SSL/TLS → Origin Server → Create Certificate** (RSA, 15 years, hostnames
   `example.com, *.example.com`), copy both PEM blocks.
2. On the server:
   ```bash
   cd /opt/nexa && mkdir -p certs
   nano certs/origin.pem      # paste the certificate
   nano certs/origin.key      # paste the private key
   chmod 600 certs/origin.key
   printf 'TLS_CERT=/certs/origin.pem\nTLS_KEY=/certs/origin.key\n' >> .env
   git pull && docker compose up -d --build web
   ```
3. Cloudflare: record **Proxied**, SSL mode **Full (strict)**, *Always Use HTTPS* on.

*Quick — terminate TLS at Cloudflare (no certificate at all):*

```bash
cd /opt/nexa
sed -i 's|^DOMAIN=.*|DOMAIN=http://example.com|' .env
docker compose up -d --force-recreate web
```
with Cloudflare proxy on and SSL mode **Flexible** (origin stays plain HTTP).

*Another ACME directory that your network may allow:*

```bash
curl -fsSL .../install.sh | sudo bash -s -- --domain example.com \
  --acme-ca https://acme-staging-v02.api.letsencrypt.org/directory
```

**Certificate never issues** — the domain must resolve to this server and ports 80/443 must be reachable
from the internet; with Cloudflare, start with the record set to *DNS only*.

## Local development

```bash
# API  (needs sing-box on PATH: https://sing-box.sagernet.org/installation/)
cd backend
python -m venv .venv && . .venv/bin/activate
pip install -r requirements.txt
SINGBOX_BIN="$(command -v sing-box)" uvicorn app.main:app --reload --port 8000

# Web
cd frontend
npm install
npm run dev          # http://localhost:5173  (/api proxied to :8000)
```

`npm run build` produces a static bundle in `frontend/dist`; the container copies it into Caddy.

## API

| Method | Path | Description |
| --- | --- | --- |
| `GET` | `/api/health` | version + engine status |
| `POST` | `/api/analyze` | `{ input, subscription_url, speed_test, size_mb, samples }` → `{ job_id }` |
| `GET` | `/api/jobs/{id}` | full report (progress, per-config results, ranking) |
| `GET` | `/api/jobs/{id}/wait` | same payload, long-polled until the job finishes |
| `GET` | `/api/docs` | interactive OpenAPI docs |

```bash
curl -s https://analyze.example.com/api/analyze \
  -H 'content-type: application/json' \
  -d '{"input":"vless://uuid@host:443?security=tls&sni=example.com#node","speed_test":true,"size_mb":10}'
```

Jobs are held in memory for 45 minutes; up to 20 configs per analysis, 3 tested in parallel.

## Notes on safety

- Subscription URLs are fetched server-side with a private-address guard (no SSRF into the host).
- Everything runs in containers; the API container has no published ports (only Caddy is exposed).
- Rate limit: 12 analyses per IP per 10 minutes.
- The tester opens outbound connections by design — that is what "testing a config" means. Do not
  run it on a host where egress is restricted.

## Layout

```
backend/    FastAPI service, parser, sing-box supervisor, measurements, scoring
frontend/   React + TypeScript + Tailwind dashboard (custom icon set, RTL Persian UI)
deploy/     Caddyfile + edge Dockerfile (dashboard build → Caddy)
install.sh  zero-touch installer with automatic HTTPS
```

## License

MIT — see [LICENSE](./LICENSE).
