# NEXGUARD

**Network control plane for secure proxy delivery** — panel, dashboard and CLI in one service.

The application lives in [`panel-main/`](./panel-main). Brand tokens, assets and rebrand notes:
[`panel-main/BRAND.md`](./panel-main/BRAND.md).

## One-command install (Ubuntu/Debian, Rocky/Alma, root)

```bash
curl -fsSL https://raw.githubusercontent.com/PersianGulf00/NEXGUARD/main/panel-main/install.sh | sudo bash
```

The installer installs Docker when needed, fetches the source, compiles the dashboard inside the
image, generates `.env`, starts the panel, waits for `/health` and prints a one-time owner setup key.

Common flags (pass after `bash -s --` when piping):

```bash
# custom port + domain (enables HTTPS-aware cookies/passkeys)
curl -fsSL https://raw.githubusercontent.com/PersianGulf00/NEXGUARD/main/panel-main/install.sh \
  | sudo bash -s -- --port 8080 --domain panel.example.com

# custom install directory
curl -fsSL https://raw.githubusercontent.com/PersianGulf00/NEXGUARD/main/panel-main/install.sh \
  | sudo bash -s -- --dir /opt/nexguard

# uninstall (stops containers, removes the install directory)
curl -fsSL https://raw.githubusercontent.com/PersianGulf00/NEXGUARD/main/panel-main/install.sh \
  | sudo bash -s -- --uninstall
```

From a checkout instead of a pipe:

```bash
git clone https://github.com/PersianGulf00/NEXGUARD.git
sudo bash NEXGUARD/panel-main/install.sh --port 8000
```

## After install

| What | Where |
| --- | --- |
| Dashboard | `http://<server>:8000/dashboard/` |
| API docs | `http://<server>:8000/docs` |
| Data | `/var/lib/nexguard` |
| Setup key | printed by the installer, or `docker compose exec nexguard nexguard-cli generate-temp-key` |

Open the dashboard → **Owner access** → paste the key to create the owner account.

## Manual run (development)

```bash
cd panel-main
uv sync                       # Python dependencies
bun install --cwd dashboard   # dashboard dependencies
uv run main.py                # panel + dashboard on :8000
```

## License

AGPL-3.0 — see [`panel-main/LICENSE`](./panel-main/LICENSE). Copyright notices of the upstream
authors are kept intact.
