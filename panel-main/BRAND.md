# NEXGUARD — brand & rebrand notes

This tree is a rebranded build of the panel. Everything user-facing says **NEXGUARD**;
the visual language (palette, type, logo, surfaces) is new.

## Identity

| Token | Value |
| --- | --- |
| Name (display) | `NEXGUARD` |
| Name (short / prose) | `NexGuard` |
| Persian | نکس‌گارد |
| Tagline | `Network Control Plane` |
| Description | Unified network control plane for secure proxy delivery. |
| Version | `1.0.0` |

## Colour

| Token | Light | Dark |
| --- | --- | --- |
| `--background` | `210 26% 97%` | `217 32% 8%` |
| `--card` | `0 0% 100%` | `217 28% 10.5%` |
| `--primary` (signal teal) | `168 76% 30%` | `168 84% 45%` |
| `--primary-foreground` | `0 0% 100%` | `216 40% 6%` |
| `--sidebar-background` | `212 30% 94%` | `218 34% 7%` |
| `--brand-from` → `--brand-to` | `168 84% 44%` → `199 92% 56%` (mint → azure) |
| charts | teal · cyan · indigo · amber · rose |
| `--radius` | `0.75rem` |

Tokens live in `dashboard/src/index.css` (`:root` / `.dark`) **and** in
`dashboard/src/constants/color-themes.ts` (`baseColors.default`, applied at runtime by the
theme provider) and in `app/templates/subscription/index.html`.

## Typography

Self-hosted variable fonts in `dashboard/public/statics/fonts/brand/`:

- **NG Display** — Outfit (wordmark, headings, eyebrows)
- **NG Sans** — Geist (UI body, Latin) with Vazirmatn for Persian/Arabic script

Loaded through `brand-fonts.css`; families are wired in `dashboard/tailwind.config.js`
(`fontFamily.body`, `fontFamily.display`).

## Logo & icons

`dashboard/public/statics/favicon/`

| File | Use |
| --- | --- |
| `logo.svg` | vector master (hex-shield + N monogram) |
| `logo.png` | mark for **dark** UI |
| `logo-dark.png` | mark for **light** UI |
| `logo-pwa.png`, `android-chrome-*.png`, `apple-touch-icon.png`, `mstile-*.png` | app icons |
| `favicon.ico` | 16/32/48/64/128 browser icon |

`site.webmanifest` and `index.html` carry the new name, theme colour `#080d15` and metadata.

## UI changes

- Login: split layout — brand story (tagline, hero copy, feature chips, gradient rail) on the
  left, glass auth card on the right; language/theme moved to the header.
- Sidebar: new logo lockup with wordmark + tagline, brand-gradient active rail, rounded nav pills.
- Page headers: gradient hairline, display face for titles.
- Removed upstream community widgets: donation nag, GitHub-star buttons, star goal widget,
  Telegram/GitHub links, promotional top bar, release-update banner (self-hosted panel has no
  upstream feed — set `GITHUB_API_URL` in `dashboard/src/hooks/use-version-check.ts` to restore).
- Removed the seasonal snowfall decoration.
- Subscription page: new palette, `NEXGUARD` eyebrow, brand accent.
- Swagger/API explorer: `NEXGUARD API`, brand-coloured chrome.

## Deliberately unchanged (compatibility)

These still carry the upstream name because renaming them would break installs or running nodes:

1. **AGPL-3.0** — `LICENSE` and the copyright notices stay intact (required by the license).
2. **`@pasarguard/{core-kit,xray-config-kit,wireguard-config-kit}`** — public npm packages used by
   the dashboard bundle. Republish them under `@nexguard/*` and update `dashboard/package.json`
   plus the imports in `dashboard/src/features/core-editor/**` to drop the last developer-visible trace.
3. **`pasarguard-node-bridge`** — the Python node bridge dependency (`PasarGuardNodeBridge`
   imports in `app/node/**`). Needed to talk to node agents.
4. **NATS subject/bucket defaults** were renamed to `nexguard.*`. Any node agent you run must use
   the same names, or set the `NATS_*` variables on both sides.

## Repairs made while rebranding

- Fixed 32 Python-2 style `except A, B:` clauses (21 files) and one in `main.py` that blocked startup.
- `vite.config.mts`: raised the Workbox precache limit to 6 MiB so the Monaco chunk no longer
  breaks `vite build`.
- `docker-compose.yml` now builds from this tree (`build: .`) instead of pulling a remote image.
