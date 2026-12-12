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
| `--no-https` | serve plain HTTP on port 80 (no certificate) |
| `--uninstall` | stop and remove everything, including certificates |
| `--help` | full usage |

Update later with:

```bash
cd /opt/nexa && git pull && docker compose up -d --build
```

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
