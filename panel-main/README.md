<p align="center">
  <img src="./dashboard/public/statics/favicon/logo-pwa.png" width="120" alt="NEXGUARD" />
</p>

<h1 align="center">NEXGUARD</h1>

<p align="center"><strong>Unified network control plane for secure proxy delivery</strong></p>

<p align="center"><a href="./README-fa.md">فارسی</a> · <a href="./README-ru.md">Русский</a> · <a href="./README-zh-cn.md">简体中文</a></p>

---

NEXGUARD is a self-hosted panel for running proxy infrastructure at scale. It bundles
user and subscription management, multi-node orchestration, live traffic accounting,
usage limits and a complete management UI in a single service.

## Highlights

- **Users & subscriptions**: per-user quota, expiry, HWID locking, subscription links and QR codes.
- **Multi-node**: gRPC/REST node bridge, health probing, rolling restarts, per-node sync.
- **Cores**: Xray and WireGuard configuration editors with validation before apply.
- **Live accounting**: bandwidth collection, per-user and per-node statistics, resettable counters.
- **Access control**: owners, admins, granular admin roles, scoped API keys and passkeys.
- **Automation**: scheduled jobs, Telegram bot, webhooks, Discord delivery and NATS-backed workers.
- **Operator friendly**: dark/light theme, RTL support, PWA installable dashboard, built-in API explorer.

## One-command install

```bash
curl -fsSL https://raw.githubusercontent.com/PersianGulf00/NEXGUARD/main/panel-main/install.sh | sudo bash
```

Installs Docker if missing, fetches the source, builds the dashboard inside the image, writes
`.env`, starts the panel, waits for `/health`, creates the owner account and verifies the login —
a fresh server ends up with a ready-to-use panel, no manual step.
Flags: `--port`, `--domain`, `--user`, `--password`, `--reset-password`, `--dir`, `--ref`,
`--uninstall` (see `bash install.sh --help`).

## Quick start (Docker, manual)

```bash
cp .env.example .env          # set port / domain / extra options
docker compose up -d --build  # builds image + dashboard
docker compose exec nexguard nexguard-cli create-owner --username admin --password 'Str0ngPass!'
```

Open `http://<host>:8000/dashboard/` and sign in with those credentials. The one-time setup key
flow (`nexguard-cli generate-temp-key` + **Owner access**) still works if you prefer it, and
`create-owner ... --reset-password` recovers a lost owner password.
(Dashboard assets are compiled by the `dashboard` stage of the Dockerfile, so no Node/Bun is
needed on the host.)

## Run from source

```bash
uv sync                     # install Python dependencies
bun install --cwd dashboard # install dashboard dependencies
uv run main.py              # start panel + dashboard
```

The dashboard is built automatically on first start; a local build also works:

```bash
cd dashboard && bun run build
```

## Configuration

All settings live in environment variables (see `.env.example`). The most important ones:

| Variable | Purpose |
| --- | --- |
| `UVICORN_HOST` / `UVICORN_PORT` | Bind address of the panel |
| `SQLALCHEMY_DATABASE_URL` | Database DSN (SQLite by default) |
| `JWT_ACCESS_TOKEN_SECRET_KEY` | Token signing secret |
| `SUBSCRIPTION_URL_PREFIX` | Public base URL used in subscription links |
| `NATS_*` | Worker, node and scheduler subjects/buckets |
| `TELEGRAM_API_TOKEN`, `TELEGRAM_ADMIN_ID` | Bot integration |

Optional SSL: set `UVICORN_SSL_CERTFILE` and `UVICORN_SSL_KEYFILE` to serve HTTPS directly.

## Project layout

```
app/          FastAPI application (routers, models, jobs, nodes, telegram, notifications)
dashboard/    React + Vite dashboard (TypeScript, Tailwind)
cli/          Typer-based command line interface
tests/        pytest suite (API + telegram)
```

## Testing

```bash
uv run pytest
```

## License

NEXGUARD is distributed under the **GNU Affero General Public License v3.0** — see
[LICENSE](./LICENSE). The license text and copyright notices of the upstream authors
are kept intact, as the AGPL requires.
