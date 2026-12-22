# MTG Python Deckbuilder

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Python 3.11+](https://img.shields.io/badge/python-3.11+-blue.svg)](https://www.python.org/downloads/)
[![Docker](https://img.shields.io/badge/docker-supported-blue.svg)](https://www.docker.com/)

A web-first Commander/EDH deckbuilder with a shared core for CLI, headless, and Docker workflows. It builds curated decks, enforces bracket policies, understands owned cards, and ships a modern FastAPI + HTMX UI.

- **Web UI priority**: All homepage actions map to the sections below.
- **Shared logic**: Web, CLI, and headless runs use the same builder engine and exports.
- **Deterministic outputs**: Random modes respect seeds, include/exclude lists, and bracket rules.
- **Data-aware UX**: Owned library, themes, commanders, diagnostics, and logs live side-by-side.

---

## Table of contents
- [Quick start](#quick-start)
- [Homepage guide](#homepage-guide)
  - [Build a Deck](#build-a-deck)
  - [Initial Setup](#initial-setup)
  - [Owned Library](#owned-library)
  - [Browse Commanders](#browse-commanders)
  - [Browse Cards](#browse-cards)
  - [Browse Themes](#browse-themes)
  - [Finished Decks](#finished-decks)
  - [Random Build](#random-build)
  - [Diagnostics](#diagnostics)
  - [View Logs](#view-logs)
  - [Help & Guides](#help--guides)
- [User accounts](#user-accounts)
- [CLI & headless flows](#cli--headless-flows)
- [Data, exports, and volumes](#data-exports-and-volumes)
- [Environment variables](#environment-variables)
- [Project layout](#project-layout)
- [Development setup](#development-setup)
- [Troubleshooting](#troubleshooting)
- [Contributing](#contributing)
- [Supply chain security](#supply-chain-security)
- [License & attribution](#license--attribution)
- [Further reading](#further-reading)

---

## Quick start
Pick the path that fits your setup. All commands target Windows PowerShell.

### Option 1: Docker Compose (recommended web experience)
```powershell
docker compose up --build --no-deps -d web
```
The Web UI starts on http://localhost:8080. First boot seeds data, refreshes decks, and tags cards automatically (see env defaults in `docker-compose.yml`). Use `docker compose stop web` / `docker compose start web` to pause or resume.

> **Production tip**: copy `secrets.env.example` to `secrets.env` and fill in `SESSION_SECRET`, `ADMIN_USERNAME`/`ADMIN_PASSWORD`, and SMTP credentials before your first start. The file is gitignored and loaded automatically by compose.

### Option 2: Docker Hub image
```powershell
docker run --rm -p 8080:8080 `
  -v "${PWD}/deck_files:/app/deck_files" `
  -v "${PWD}/logs:/app/logs" `
  -v "${PWD}/csv_files:/app/csv_files" `
  -v "${PWD}/config:/app/config" `
  -v "${PWD}/owned_cards:/app/owned_cards" `
  -v "${PWD}/data:/app/data" `
  mwisnowski/mtg-python-deckbuilder:latest
```
Brings up the same web UI using the prebuilt image. All volumes persist on the host.

### Option 3: Run from source
```powershell
python -m venv .venv
.\venv\Scripts\Activate.ps1
pip install -r requirements.txt
uvicorn code.web.app:app --host 127.0.0.1 --port 8080
```
CLI entry point: `python code/main.py`. Headless convenience runner: `python code/headless_runner.py --commander "..." --primary-choice 1`.

For deeper Docker notes (including headless runs, impersonating CLI via compose, and maintenance scripts) see [`DOCKER.md`](DOCKER.md).

---

## Homepage guide
Every tile on the homepage connects to a workflow. Use these sections as your tour.

### Build a Deck
Start here for interactive deck creation.
- Pick commander, themes (primary/secondary/tertiary), bracket, and optional deck name in the unified modal.
- **Build X and Compare** (`ENABLE_BATCH_BUILD=1`, default): Build 1-10 decks with the same configuration to see variance
  - Parallel execution (max 5 concurrent) with real-time progress and dynamic time estimates
  - Comparison view shows card overlap statistics and individual build summaries
  - **Synergy Builder**: Analyze builds and create optimized "best-of" deck scored by frequency, EDHREC rank, and theme tags
  - Rebuild button for quick iterations, ZIP export for all builds
  - See `docs/user_guides/batch_build_compare.md` for full guide
- **Quick Build**: One-click automation runs the full workflow with live progress (Creatures → Spells → Lands → Final Touches → Summary). Available in New Deck wizard.
- **Skip Controls**: Granular stage-skipping toggles in New Deck wizard (21 flags: land steps, creature stages, spell categories). Auto-advance without approval prompts.
- **Combo preferences**: configure combo count target and early/late balance in the Preferences step of the wizard.
- Add supplemental themes in the **Additional Themes** section (ENABLE_CUSTOM_THEMES): fuzzy suggestions, removable chips, and strict/permissive matching toggles respect `THEME_MATCH_MODE` and `USER_THEME_LIMIT`.
- Partner mechanics (ENABLE_PARTNER_MECHANICS): Step 2 and the quick-start modal auto-enable partner controls for eligible commanders, show only legal partner/background/Doctor options, and keep previews, warnings, and theme chips in sync.
  - Partner suggestions (ENABLE_PARTNER_SUGGESTIONS): ranked chips appear beside the partner selector, recommending popular partner/background/Doctor pairings based on the analytics dataset; selections respect existing partner mode and lock states.
  - Partner: pick a second commander from the filtered dropdown labeled “Partner commander”; the background picker clears automatically.
  - Partner With: the canonical partner pre-fills and surfaces an opt-out chip so you can keep or swap the suggestion.
  - Doctor / Doctor’s Companion: Doctors list legal companions (and vice versa) with role labels, and the opt-out chip mirrors Partner With behavior.
  - Background: choose a Background instead of a second commander; partner selectors hide when not applicable.
- Locks, Replace, Compare, and Permalinks live in Step 5.
- Exports (CSV, TXT, compliance JSON, summary JSON) land in `deck_files/` and reuse your chosen deck name when set. CSV/TXT headers now include commander metadata (names, partner mode, colors) so downstream tools can pick up dual-commander context without extra parsing.
- `ALLOW_MUST_HAVES=1` (default) enables include/exclude enforcement.
- `WEB_AUTO_ENFORCE=1` re-runs bracket enforcement automatically after each build.
- `WEB_STAGE_ORDER=new` (default) runs creatures/spells before lands for better pip analysis. Use `legacy` for original lands-first order.
- `WEB_IDEALS_UI=slider` (default) shows interactive range sliders for ideal counts with live validation. Use `input` for traditional text boxes.
- See [`docs/user_guides/build_wizard.md`](docs/user_guides/build_wizard.md) for the full 8-step wizard walkthrough.

### Manual Deck Builder
Skip the automated pipeline and build a deck yourself.
- Pick a commander (and optional themes/bracket/budget), then browse the full color-identity-legal card pool: filter by role, sort by relevance/mana value/name/price, or search by name.
- Add and remove cards one at a time; a live role-health bar tracks Ramp/Removal/Draw/Lands/Threats against target counts (green/yellow/red).
- Hovering a pool card surfaces a few alternative "Other Good Options" in the same role and a similar mana value.
- Save the finished deck (eligible for Suggested Upgrades and Import Analysis like any other deck) or export CSV/TXT without saving.
- Controlled by `ENABLE_MANUAL_BUILDER` (default: enabled).
- See [`docs/user_guides/manual_builder.md`](docs/user_guides/manual_builder.md) for the full guide.

### Initial Setup
Refresh data and caches when formats shift.
- **First run**: Auto-downloads pre-tagged card database from GitHub (instant setup)
- **Manual refresh**: Download button in web UI or run setup locally
- Runs card downloads, data generation, smart tagging (keywords + protection grants), and commander catalog rebuilds
- Controlled by `SHOW_SETUP=1` (on by default in compose)
- **Force a full rebuild (setup + tagging)**:
  ```powershell
  # Docker:
  docker compose run --rm web python -c "from code.file_setup.setup import initial_setup; from code.tagging.tagger import run_tagging; initial_setup(); run_tagging()"
  
  # Local (with venv activated):
  python -c "from code.file_setup.setup import initial_setup; from code.tagging.tagger import run_tagging; initial_setup(); run_tagging()"
  
  # With parallel processing (faster):
  python -c "from code.file_setup.setup import initial_setup; from code.tagging.tagger import run_tagging; initial_setup(); run_tagging(parallel=True)"
  
  # With parallel processing and custom worker count:
  python -c "from code.file_setup.setup import initial_setup; from code.tagging.tagger import run_tagging; initial_setup(); run_tagging(parallel=True, max_workers=4)"
  ```
- **Rebuild only data without tagging**:
  ```powershell
  # Docker:
  docker compose run --rm web python -c "from code.file_setup.setup import initial_setup; initial_setup()"
  
  # Local:
  python -c "from code.file_setup.setup import initial_setup; initial_setup()"
  ```
- **Run only tagging (CSVs must exist)**:
  ```powershell
  # Docker:
  docker compose run --rm web python -c "from code.tagging.tagger import run_tagging; run_tagging()"
  
  # Local:
  python -c "from code.tagging.tagger import run_tagging; run_tagging()"
  
  # With parallel processing (faster):
  python -c "from code.tagging.tagger import run_tagging; run_tagging(parallel=True)"
  
  # With parallel processing and custom worker count:
  python -c "from code.tagging.tagger import run_tagging; run_tagging(parallel=True, max_workers=4)"
  ```
  **Note**: If `THEME_MIN_CARDS` > 1 (default: 5), theme stripping automatically runs after tagging completes. This removes low-card themes from parquet files, catalog YAML, and rebuilds theme_list.json. Set `THEME_MIN_CARDS=1` to disable automatic stripping.
- **Rebuild only the commander catalog**:
  ```powershell
  # Docker:
  docker compose run --rm web python -m code.scripts.refresh_commander_catalog
  
  # Local:
  python -m code.scripts.refresh_commander_catalog
  ```

### Owned Library
Keep track of cards you own.
- Upload `.txt` or `.csv` lists; the app enriches and deduplicates entries.
- Owned-only and Prefer-owned build modes live in the New Deck modal.
- `owned_cards/` is persisted via volume mounting (`OWNED_CARDS_DIR=/app/owned_cards`).
- Enable virtualization for large libraries with `WEB_VIRTUALIZE=1`.

### Browse Commanders
Explore the curated commander catalog.
- Powered by `csv_files/commander_cards.csv`.
- Toggle the tile with `SHOW_COMMANDERS=1`.
- Refresh via Initial Setup or the commander catalog script above.
- MDFC merges and compatibility snapshots are handled automatically; use `--compat-snapshot` on the refresh script to emit an unmerged snapshot.

### Browse Cards
Search and explore all 29,839 Magic cards.
- **Search & Filters**: Smart autocomplete for card names and themes, multi-theme filtering (up to 5), color identity, type, rarity, CMC range, power/toughness
- **Sorting**: Name A-Z/Z-A, CMC Low/High, Power High, EDHREC Popular
- **Card Details** (optional): Enable with `ENABLE_CARD_DETAILS=1` for individual card pages with similar card recommendations
- **Choose Printing**: click the printing icon on any card tile to pick a specific printing (art/set) from a picker of that card's known printings; the choice is session-scoped like locks, swaps the tile's artwork and price immediately, round-trips through permalinks, and is shared across Card Browser, Build Review, Finished Decks, Owned Library, and Card Details
- **Keyboard Shortcuts**: `Enter` to add matches, `Shift+Enter` to apply filters, double `Esc` to clear all
- **Shareable URLs**: Filter state persists in URL for easy sharing
- Fast lookups powered by pre-built card index and optional similarity cache (`SIMILARITY_CACHE_ENABLED=1`)

### Browse Themes
Investigate theme synergies and diagnostics.
- `ENABLE_THEMES=1` keeps the tile visible (default).
- Theme cards display three badge types:
  - **Quality** (Excellent/Good/Fair/Poor): editorial score based on synergy depth and card count. Toggle with `SHOW_THEME_QUALITY_BADGES`.
  - **Pool size** (Vast/Large/Moderate/Small/Tiny): number of on-theme cards in the catalog. Toggle with `SHOW_THEME_POOL_BADGES`.
  - **Popularity**: how often the theme appears in builds. Toggle with `SHOW_THEME_POPULARITY_BADGES`.
  - Filter chips let you narrow the catalog by any badge combination. Toggle with `SHOW_THEME_FILTERS`.
- Extra tooling (`/themes/metrics`, uncapped synergies, editorial quality) is gated by `WEB_THEME_PICKER_DIAGNOSTICS=1`.
- Rebuild the merged catalog as needed:
  ```powershell
  docker compose run --rm --entrypoint bash web -lc "python -m code.scripts.build_theme_catalog"
  ```
- Generate the normalized supplemental theme catalog (commander & card counts) for user-added themes:
  ```powershell
  python -m code.scripts.generate_theme_catalog --output config/themes/theme_catalog.csv
  ```
  Add `--logs-dir logs/generated` to mirror the CSV for diffing, or `--csv-dir` to point at alternate datasets.
- Advanced editorial knobs (`EDITORIAL_*`, `SPLASH_ADAPTIVE`, etc.) live in `.env.example` and are summarized in the env table below.

### Finished Decks
Review, compare, export, and improve previous builds.
- Reads from the `deck_files/` volume.
- Compare view can diff two builds, copy summaries, and download text lists.
- Locks, replace history, and compliance metadata persist per deck.
- All card prices display both TCGPlayer and Card Kingdom values side by side, reflecting any printing chosen via **Choose Printing** (see Browse Cards above).
- **Deck visibility**: mark any deck Private, Unlisted, or Public from the deck page or the Finished Decks list; Unlisted/Public decks get a shareable link (`/decks/<username>/<deck-name>`) with a one-click copy button. Public decks from other accounts appear in an "Other Users' Decks" section with commander/theme search and a "Personal only" toggle. Set a default visibility on your [profile page](#user-accounts) that applies to new builds, or override it per-build in the New Deck wizard.
- **Buy This Deck**: one-click shopping cart export sends the full deck list to TCGPlayer or Card Kingdom for mass purchase; available on the deck view toolbar.
- **Potential Upgrades**: every saved deck has a "Potential Upgrades" button that surfaces algorithmically ranked suggestions across three tabs: New Cards (first printings from recent sets), General Upgrades (full legal pool by theme/role fit), and Possible Upgrades (candidates that didn't find a confident swap target). Each suggestion shows scored swap targets; clicking a swap button rewrites the deck file in place. Controlled by `ENABLE_UPGRADE_SUGGESTIONS`, `UPGRADE_PAGE_SIZE`, and `UPGRADE_WINDOW_MONTHS`.
- See [`docs/user_guides/suggested_upgrades.md`](docs/user_guides/suggested_upgrades.md) for scoring details, swap interpretation, and caveats.

### Random Build
Spin up surprise decks with deterministic fallbacks.
- Enable backend endpoints with `RANDOM_MODES=1` and the UI tile with `RANDOM_UI=1`.
- Fine-tune with `RANDOM_MAX_ATTEMPTS`, `RANDOM_TIMEOUT_MS`, `RANDOM_PRIMARY_THEME`, `RANDOM_SEED`, and `RANDOM_AUTO_FILL`.
- **Constraints**: use `RANDOM_CONSTRAINTS` (inline JSON) or `RANDOM_CONSTRAINTS_PATH` (file) to restrict color identity or CMC range for random picks.
- **Theme fallback cascade**: when all three themes cannot be satisfied together, the builder progressively drops themes down to a single-theme or full-pool build, showing a color-coded notice explaining the fallback.
- Random flows honor include/exclude lists, owned filters, and bracket enforcement.
- See [`docs/user_guides/random_build.md`](docs/user_guides/random_build.md) for the full guide including seeds, constraints, and rate limiting.

### Diagnostics
Peek at health & performance.
- Enabled via `SHOW_DIAGNOSTICS=1`.
- `/diagnostics` summarizes system status, feature flags, and theme metrics.
- `/diagnostics/quality` shows the theme quality dashboard: catalog health overview, badge distribution, and editorial scoring breakdown.
- `/healthz` offers a lightweight probe (`{status, version, uptime_seconds}`).
- Press `v` inside virtualized lists (when `WEB_VIRTUALIZE=1`) to view grid diagnostics.

### View Logs
Tail and download logs without leaving the browser.
- Enabled via `SHOW_LOGS=1`.
- `/logs` shows recent entries, filtering, and copy-to-clipboard.
- Raw files live under the mounted `logs/` directory.
- `/status/logs?tail=N` returns JSON payloads for automation.

### Help & Guides
Browse all user guides without leaving the browser.
- Accessible at `/help`: a guide index listing every guide with descriptions and deep-linking anchor support.
- Each guide page displays a sidebar table of contents for quick navigation.
- Contextual help icons throughout the build wizard link directly to the relevant guide section without interrupting the workflow.
- Also reachable via the "Help & Guides" button on the home page.

### Public API
A full JSON REST API mirroring the web UI's core features, for scripting and third-party clients.
- Base path `/api/v1`; every response is a JSON envelope (`{"ok": true, "data": ...}` or `{"ok": false, "error": ..., "code": ...}`).
- Covers deck building (auto, guided, and manual modes), deck management, card/commander/theme browsing, owned-card lists, price checks, upgrade suggestions, and account auth (register/login/logout), all authenticated with per-account API keys (`Authorization: Bearer <key>`).
- Interactive docs at `/api/v1/docs` (Swagger UI) and `/api/v1/redoc`; toggle both with `API_DOCS_ENABLED`.
- CORS is open to any origin by default so browser-based clients (e.g. the mobile companion app's web dev build) work with no setup; restrict with `CORS_ALLOWED_ORIGINS` (comma-separated allow-list) or disable entirely with `CORS_ALLOWED_ORIGINS=none`.

---

## User accounts

### Guest mode
The app works without any sign-up. Unauthenticated visitors automatically use a shared Guest account; decks are saved per-session but are not private.

### Registration & login
- Register at `/auth/register` (username, email, password).
- Log in at `/auth/login`; a session cookie is set on success.
- Your decks and owned-card lists are isolated in user-specific directories.
- **Login protection**: 5 failed attempts per IP in 10 minutes, or 10 failed attempts for the same username in 15 minutes, triggers a temporary lockout.

### Admin account
An env-based admin account is used to access the admin panel and restricted pages (Setup, Diagnostics, Logs) before any DB users are promoted to admin.

1. Copy `secrets.env.example` to `secrets.env`.
2. Set `ADMIN_USERNAME`, `ADMIN_PASSWORD`, and `SESSION_SECRET` (generate with `openssl rand -hex 32`).
3. Restart the container. Log in with those credentials to access `/admin/`.
4. Once you have promoted a DB user to admin via the admin panel, you can disable the env account with `ADMIN_ENABLED=0`.

### Admin panel (`/admin/`)
- Create, activate/deactivate, and delete user accounts
- Grant or revoke admin role (cannot revoke your own admin)
- Change user passwords (shown only when SMTP is not configured)
- View the audit log (`/admin/audit`) — last 200 auth and admin events

### Profile page (`/auth/profile`)
Logged-in users can change their own password from the profile page.

### Password reset & SMTP
Set `SMTP_HOST` (and other `SMTP_*` vars) in `secrets.env` to enable email. Three email types are sent when SMTP is configured:
- **Welcome email** — on self-registration
- **Account-created email** — when admin creates a user (includes a one-time set-password link)
- **Password-reset email** — via the "Forgot password?" flow

When SMTP is not configured, the "Forgot password?" page shows a "contact your administrator" message instead of the email form. Reset URLs are written to the app log for development use.

Set `ENABLE_SMTP=0` in `docker-compose.yml` to disable email delivery without removing credentials from `secrets.env`.

See [`DOCKER.md`](DOCKER.md) for the full list of SMTP and auth env vars.

---

## CLI & headless flows
The CLI and headless runners share the builder core.
- Launch menu-driven CLI: `python code/main.py`.
- Run headless (non-interactive) builds: `python code/headless_runner.py --commander "..." --primary-choice 1 --add-lands true`.
- In Docker, set `APP_MODE=cli` (and optionally `DECK_MODE=headless`) to switch the container entrypoint to the CLI.
- Config precedence is CLI flags > environment variables > defaults.
- Dual-commander support (feature-flagged): `--secondary-commander` or `--background` (mutually exclusive) can be supplied alongside `--enable-partner-mechanics true` or `ENABLE_PARTNER_MECHANICS=1`; Partner With and Doctor/Doctor’s Companion pairings auto-resolve (respecting opt-outs), and dry runs (`--dry-run`) echo the resolved pairing.

---

## Budget Mode
Control total deck cost and per-card price targets.
- Enable with `ENABLE_BUDGET_MODE=1` (default: on). Adds budget controls and a price summary panel to the builder.
- Set a **total budget cap** and an optional **per-card price ceiling** in the New Deck modal (UI inputs, not env vars).
- **Soft enforcement only**: cards exceeding the per-card ceiling are filtered from the selection pool, but no cards are hard-rejected from the final result. A budget summary shows total cost and flags over-budget cards for review.
- Pool tolerance (`BUDGET_POOL_TOLERANCE`, default `0.15`): fractional headroom above the ceiling before exclusion (e.g. `0.15` = 15%). Smooths results for borderline-priced cards.
- Price data shows both TCGPlayer and Card Kingdom prices, sourced from Scryfall bulk data and cached locally. `PRICE_LAZY_REFRESH=1` refreshes stale entries in the background.
- Price charts in the deck summary show total spend broken down by card role category.
- See [`docs/user_guides/budget_mode.md`](docs/user_guides/budget_mode.md) for the full guide, FAQ, and export details.

---

## Smart Land Bases
Automatic land count and basics-to-duals ratio based on deck speed and color intensity.
- Enabled by default; toggle per-build via the **Smart Land Bases** checkbox in the New Deck modal. Use `LAND_PROFILE` or `LAND_COUNT` for headless/CLI overrides.
- **Speed detection**: commander CMC blended with pool average CMC determines fast (33 lands), mid (35), or slow (37–39) targets.
- **Profile selection**: 1–2 color / low-pip decks get a basics-heavy profile; 3+ color / high-pip decks get a fixing-heavy profile with minimal basics.
- **ETB tapped tolerance** is adjusted automatically: fast decks avoid tapped lands; slow decks tolerate more.
- **Budget override**: decks with a low budget cap and 3+ colors are automatically pushed to the basics-heavy profile to keep non-basic costs down.
- The **Land Summary** section shows a "Smart Lands" notice explaining the chosen profile in plain English.
- Override with `LAND_PROFILE=basics|mid|fixing` or `LAND_COUNT=<n>` env vars.
- See [`docs/user_guides/land_bases.md`](docs/user_guides/land_bases.md) for the full guide.

---

## Data, exports, and volumes
| Host path | Container path | Purpose |
| --- | --- | --- |
| `data/` | `/app/data` | SQLite user database (`users.db`) — persist to keep accounts across restarts |
| `deck_files/` | `/app/deck_files` | CSV/TXT exports, compliance JSON, summary JSON |
| `logs/` | `/app/logs` | Application logs, taxonomy snapshots |
| `csv_files/` | `/app/csv_files` | Card datasets, commander catalog, tagging metadata |
| `config/` | `/app/config` | Bracket policies, themes, card lists, partner synergy analytics |
| `owned_cards/` | `/app/owned_cards` | Uploaded owned-card libraries |

Exports follow a stable naming scheme and include a `.summary.json` sidecar containing deck metadata, resolved themes, combined commander payloads, and lock history.

---

## Environment variables
Most defaults are defined in `docker-compose.yml` and documented in `.env.example`. Highlights:

### Core modes & networking
| Variable | Default | Purpose |
| --- | --- | --- |
| `APP_MODE` | `web` | Switch between Web UI (`web`) and CLI (`cli`). |
| `DECK_MODE` | _(unset)_ | `headless` auto-runs the builder in CLI mode. |
| `HOST` / `PORT` / `WORKERS` | `0.0.0.0` / `8080` / `1` | Uvicorn settings for the web server. |

### Partner / Background mechanics (feature-flagged)
| Variable | Default | Purpose |
| --- | --- | --- |
| `ENABLE_PARTNER_MECHANICS` | `0` | Unlock partner/background commander inputs for headless runs and the web builder Step 2 UI. |
| `ENABLE_PARTNER_SUGGESTIONS` | `0` | Surface partner/background/Doctor suggestion chips backed by `config/analytics/partner_synergy.json` (auto-regenerated when missing; override path with `PARTNER_SUGGESTIONS_DATASET`). |

### Homepage visibility & UX
| Variable | Default | Purpose |
| --- | --- | --- |
| `SHOW_SETUP` | `1` | Show the Initial Setup tile. |
| `SHOW_LOGS` | `1` | Enable the logs viewer tile and endpoints. |
| `SHOW_DIAGNOSTICS` | `1` | Unlock diagnostics views and overlays. |
| `SHOW_COMMANDERS` | `1` | Enable the commander browser. |
| `CSP_UPGRADE_INSECURE_REQUESTS` | `1` | Set to `0` when serving plain HTTP on a hostname, so assets are not requested over HTTPS. |
| `ENABLE_THEMES` | `1` | Keep the theme browser and selector active. |
| `ENABLE_CUSTOM_THEMES` | `1` | Surface the Additional Themes section in the New Deck modal. |
| `SHOW_THEME_QUALITY_BADGES` | `1` | Show quality badges in theme catalog (editorial quality score). |
| `SHOW_THEME_POOL_BADGES` | `1` | Show pool size badges in theme catalog (total available cards). |
| `SHOW_THEME_POPULARITY_BADGES` | `1` | Show popularity badges in theme catalog (usage frequency). |
| `SHOW_THEME_FILTERS` | `1` | Show filter dropdowns and quick chips in theme catalog. |
| `THEME_POOL_SECTIONS` | `1` | Group themes by pool size sections (Vast/Large/Moderate/Small/Tiny). Set to `0` for a flat sorted list. |
| `WEB_VIRTUALIZE` | `1` | Opt into virtualized lists for large datasets. |
| `ALLOW_MUST_HAVES` | `1` | Enforce include/exclude (must-have) lists. |
| `SHOW_MUST_HAVE_BUTTONS` | `0` | Reveal the must include/exclude buttons and quick-add UI (requires `ALLOW_MUST_HAVES=1`). |
| `THEME` | `dark` | Default UI theme (`system`, `light`, or `dark`). |

### Budget Mode
| Variable | Default | Purpose |
| --- | --- | --- |
| `ENABLE_BUDGET_MODE` | `1` | Enable budget controls and price display throughout the builder. |
| `BUDGET_POOL_TOLERANCE` | `0.15` | Fractional overhead above the per-card ceiling before a card is excluded from the selection pool (e.g. `0.15` = 15%). |
| `PRICE_AUTO_REFRESH` | `0` | Rebuild price cache automatically once daily at 01:00 UTC. |
| `PRICE_LAZY_REFRESH` | `1` | Refresh stale per-card prices in the background (7-day TTL). |
| `PRICE_STALE_WARNING_HOURS` | `24` | Hours before a cached price is marked stale with a visual indicator. Set to `0` to disable. |

### Smart Land Bases
| Variable | Default | Purpose |
| --- | --- | --- |
| `LAND_PROFILE` | _(auto)_ | Force a specific profile: `basics`, `mid`, or `fixing`. Skips auto-detection. |
| `LAND_COUNT` | _(auto)_ | Force total land count (e.g. `36`). Skips curve calculation. |

### Random build tuning
| Variable | Default | Purpose |
| --- | --- | --- |
| `RANDOM_MODES` | _(unset)_ | Expose random build endpoints. |
| `RANDOM_UI` | _(unset)_ | Show the Random Build homepage tile. |
| `RANDOM_MAX_ATTEMPTS` | `5` | Retry budget when constraints are tight. |
| `RANDOM_TIMEOUT_MS` | `5000` | Per-attempt timeout in milliseconds. |
| `RANDOM_REROLL_THROTTLE_MS` | `350` | Minimum milliseconds between reroll requests (client-side guard). |
| `RANDOM_STRUCTURED_LOGS` | `0` | Emit structured JSON logs for random builds. |
| `RANDOM_TELEMETRY` | `0` | Enable lightweight timing/attempt metrics for diagnostics. |
| `RANDOM_PRIMARY_THEME` / `RANDOM_SECONDARY_THEME` / `RANDOM_TERTIARY_THEME` | _(blank)_ | Override selected themes. |
| `RANDOM_SEED` | _(blank)_ | Deterministic seed for reproducible builds. |
| `RANDOM_AUTO_FILL` | `1` | Allow auto-fill of missing theme slots. |
| `RANDOM_CONSTRAINTS` | _(blank)_ | Inline JSON to restrict color identity or CMC range for random builds. |
| `RANDOM_CONSTRAINTS_PATH` | _(blank)_ | Path to a JSON file containing random build constraints. |
| `RANDOM_STRICT_THEME_MATCH` | `0` | Reject random builds that do not satisfy all requested themes (disables fallback cascade). |

### Random rate limiting (optional)
| Variable | Default | Purpose |
| --- | --- | --- |
| `RATE_LIMIT_ENABLED` | `0` | Enable server-side rate limiting for random endpoints. |
| `RATE_LIMIT_WINDOW_S` | `10` | Rolling window size in seconds. |
| `RATE_LIMIT_RANDOM` | `10` | Max random attempts per window. |
| `RATE_LIMIT_BUILD` | `10` | Max full builds per window. |
| `RATE_LIMIT_SUGGEST` | `30` | Max suggestion calls per window. |

### Automation & performance
| Variable | Default | Purpose |
| --- | --- | --- |
| `WEB_AUTO_SETUP` | `1` | Auto-run setup when artifacts are missing or stale. |
| `WEB_AUTO_REFRESH_DAYS` | `7` | Refresh `cards.csv` if older than N days. |
| `WEB_TAG_PARALLEL` | `1` | Enable parallel tagging workers. |
| `WEB_TAG_WORKERS` | `4` | Worker count for tagging (compose default). |
| `CACHE_CARD_IMAGES` | `0` | Download card images to `card_files/images/` (1=enable, 0=fetch from API on demand). Requires ~3-6 GB. |
| `IMAGE_CACHE_MODE` | `default` | `default`=cache only the best printing per card (same footprint as above); `full`=cache every paper printing of every card (~12-16 GB). |
| `WEB_AUTO_ENFORCE` | `0` | Auto-apply bracket enforcement after builds. |
| `WEB_THEME_PICKER_DIAGNOSTICS` | `1` | Enable theme diagnostics endpoints. |
| `THEME_MIN_CARDS` | `5` | Minimum card count for themes. Themes with fewer cards are stripped from catalogs, JSON files, and parquet metadata during setup/tagging. Set to 1 to keep all themes. |
| `WEB_PREFETCH` | `0` | Hover-intent prefetch on the Finished Decks page; preloads the deck view after a 100 ms hover delay to eliminate CSV-parse wait on click. |

### User accounts & email
| Variable | Default | Purpose |
| --- | --- | --- |
| `SESSION_SECRET` | _(random)_ | Secret key for signing session cookies. Set in production or sessions reset on every restart. Set in `secrets.env`. |
| `SESSION_SECURE_COOKIES` | `0` | `1` = add `Secure` flag to cookies (requires HTTPS). |
| `ADMIN_USERNAME` | _(unset)_ | Username for the env-based admin account. If unset, no synthetic admin exists. Set in `secrets.env`. |
| `ADMIN_PASSWORD` | _(unset)_ | Password for the env-based admin account. Set in `secrets.env`. |
| `ADMIN_ENABLED` | `1` | Set to `0` to disable the env-based admin after promoting a DB user to admin role. |
| `ENABLE_SMTP` | `1` | Set to `0` to disable email delivery even when SMTP credentials are present. |
| `SMTP_HOST` | _(unset)_ | SMTP server. If unset (or `ENABLE_SMTP=0`), password-reset links are logged instead of emailed. Set in `secrets.env`. |
| `SMTP_PORT` | `587` | SMTP port (`587` STARTTLS / `465` SSL). |
| `SMTP_USERNAME` / `SMTP_PASSWORD` | _(unset)_ | SMTP credentials. Set in `secrets.env`. |
| `SMTP_FROM` | _(unset)_ | Sender address for all transactional emails. |
| `SMTP_TLS` / `SMTP_SSL` | `1` / `0` | STARTTLS or SSL mode. |

### Paths & overrides
| Variable | Default | Purpose |
| --- | --- | --- |
| `CSV_FILES_DIR` | `/app/csv_files` | Alternate dataset location (useful for tests). |
| `DECK_EXPORTS` | `/app/deck_files` | Override where exports land. |
| `OWNED_CARDS_DIR` / `CARD_LIBRARY_DIR` | `/app/owned_cards` | Override owned library path. |
| `CARD_INDEX_EXTRA_CSV` | _(blank)_ | Inject extra CSV data into the card index. |

### Testing aids
| Variable | Default | Purpose |
| --- | --- | --- |
| `EDITORIAL_TEST_USE_FIXTURES` | `0` | When set to `1`, editorial governance tests stage lightweight catalog fixtures instead of requiring generated YAML/JSON data. |

### Potential Upgrades
| Variable | Default | Purpose |
| --- | --- | --- |
| `ENABLE_UPGRADE_SUGGESTIONS` | `1` | Enable the Potential Upgrades page and surfacing suggestions on saved deck views. |
| `UPGRADE_PAGE_SIZE` | `16` | Number of upgrade suggestions shown per page. |
| `UPGRADE_WINDOW_MONTHS` | `6` | Months of release history considered for the New Cards tab. |

### Card Browser
| Variable | Default | Purpose |
| --- | --- | --- |
| `CARD_BROWSER_PAGE_SIZE` | `50` | Cards shown per page on the Card Browser (`/cards`). Set to `0` or leave empty to revert to the legacy infinite-scroll "Load More" experience instead of paginated browsing. |

### Public API
| Variable | Default | Purpose |
| --- | --- | --- |
| `API_DOCS_ENABLED` | `1` | Serve Swagger UI (`/api/v1/docs`) and Redoc (`/api/v1/redoc`) for the public REST API. Set to `0` to disable both in production. |
| `CORS_ALLOWED_ORIGINS` | `*` | CORS policy for the public REST API. Defaults to any origin (`*`); set a comma-separated allow-list to restrict, or `none` to disable CORS entirely. |

### Supplemental themes
| Variable | Default | Purpose |
| --- | --- | --- |
| `DECK_ADDITIONAL_THEMES` | _(blank)_ | Comma/semicolon separated list of supplemental themes to apply in headless builds. |
| `THEME_MATCH_MODE` | `permissive` | Controls fuzzy resolution strictness (`strict` blocks unresolved themes) and seeds the web UI default. |
| `USER_THEME_LIMIT` | `8` | Maximum number of user-supplied themes allowed in the web builder. |

Refer to `.env.example` for advanced editorial, taxonomy, and experimentation knobs (`EDITORIAL_*`, `SPLASH_ADAPTIVE`, `WEB_THEME_FILTER_PREWARM`, etc.). Document any newly introduced variables in the README, DOCKER guide, compose files, and `.env.example`.

---

## Project layout
```
code/                 FastAPI app, deckbuilding engine, CLI, scripts, and tests
├─ web/               Web UI (FastAPI + Jinja2 + HTMX)
├─ deck_builder/      Core builder logic and services
├─ tagging/           Tag pipelines and utilities
├─ locks/             Card locking utilities
├─ scripts/           Maintenance and editorial tools
├─ tests/             Pytest suite (web, CLI, random, tagging)
config/               Bracket policies, themes, card lists
csv_files/            Card datasets, commander catalog, theme outputs
owned_cards/          User-supplied owned lists
logs/                 Application logs and taxonomy snapshots
deck_files/           Generated deck exports (CSV/TXT/JSON)
```

---

## Development setup
1. Create and activate the virtual environment:
   ```powershell
   python -m venv .venv
   .\venv\Scripts\Activate.ps1
   ```
2. Install dependencies:
   ```powershell
   pip install -r requirements.txt -r requirements-dev.txt
   ```
3. Run the web app locally:
   ```powershell
   uvicorn code.web.app:app --host 127.0.0.1 --port 8080
   ```
4. Run tests (prefer targeted files, no wildcards):
   ```powershell
   C:/Users/Matt/mtg_python/mtg_python_deckbuilder/.venv/Scripts/python.exe -m pytest -q code/tests/test_random_determinism_comprehensive.py code/tests/test_replace_and_locks_flow.py
   ```
   Use `tasks.json` entries such as `pytest-fast-random` or `pytest-fast-locks` for quick feedback.
   Tests that need a local server on `localhost:8080` are skipped by default; start the app, then run `pytest -m manual` (worth doing before a UI release). See the [testing guide](docs/web_backend/testing.md) for test tiers.
5. Linting and type checks follow `pyproject.toml` / `mypy.ini` defaults. Keep changes minimal and well-typed.

When adding features, favor the web UI first, keep public builder APIs stable, and update documentation (CHANGELOG → RELEASE_NOTES_TEMPLATE → DOCKER → README) in that order.

---

## Troubleshooting
- **Blank page after start**: Visit `/healthz`, check `/logs`, ensure `SHOW_LOGS=1`, and inspect host `logs/` for stack traces.
- **Stale data**: Run Initial Setup or delete `card_files/processed/.tagging_complete.json` to force reseeding.
- **Owned-only build fails**: Confirm owned files were uploaded correctly and that `owned_cards/` is mounted.
- **Random build stalls**: Lower `RANDOM_MAX_ATTEMPTS`, increase `RANDOM_TIMEOUT_MS`, and verify selected themes exist via `/themes/`.
- **Commander list outdated**: Rerun the commander refresh script or Initial Setup.
- **Sessions reset on restart**: Set `SESSION_SECRET` in `secrets.env` — without it a new random key is generated each time.
- **Admin login not working**: Verify `ADMIN_USERNAME` and `ADMIN_PASSWORD` are set in `secrets.env` (plain `KEY=VALUE` format) and `ADMIN_ENABLED` is not `0`.
- **Password-reset emails not arriving**: Confirm `SMTP_HOST` is set in `secrets.env` and `ENABLE_SMTP=1`. Reset URLs are logged to `logs/` when SMTP is not configured.

---

## Contributing
Pull requests are welcome; follow the conventional commit style, keep diffs focused, add or update tests when behavior changes, and document new env vars or workflows. Review `CONTRIBUTING_EDITORIAL.md` for editorial tooling guidance.

---

## Supply chain security
Every tagged release includes SBOM (Software Bill of Materials) files attached to the GitHub Release assets:

| File | Format | Contents |
|------|--------|----------|
| `sbom-source.spdx.json` | SPDX 2.x JSON | Python dependency tree from source |
| `sbom-source.cyclonedx.json` | CycloneDX JSON | Python dependency tree from source |
| `sbom-image-vX.Y.Z.cyclonedx.json` | CycloneDX JSON | Full container image (OS + app) |

Build provenance attestations are published to the GitHub Attestations API for the multi-arch container image. To verify:

```bash
gh attestation verify oci://docker.io/mwisnowski/mtg-python-deckbuilder:latest \
  --repo mwisnowski/mtg_python_deckbuilder
```

To inspect an SBOM locally (requires [Syft](https://github.com/anchore/syft)):

```bash
syft convert sbom-source.cyclonedx.json -o table
```

---

## License & attribution
Licensed under the [MIT License](LICENSE). Card data and imagery are provided by [Scryfall](https://scryfall.com); please respect their [API terms](https://scryfall.com/docs/api).

---

## Further reading

### User guides (also accessible in-app at `/help`)
- [Build Wizard](docs/user_guides/build_wizard.md) – 8-step wizard flow, theme picker, combo preferences, and ideal count sliders.
- [Manual Deck Builder](docs/user_guides/manual_builder.md) – build a deck yourself by browsing the pool, adding/removing cards, and tracking role health.
- [Batch Build & Compare](docs/user_guides/batch_build_compare.md) – parallel builds, overlap statistics, and Synergy Builder.
- [Quick Build & Skip Controls](docs/user_guides/quick_build_skip_controls.md) – auto-advance stages and stage order.
- [Bracket Compliance](docs/user_guides/bracket_compliance.md) – enforcement modes, card lists, and rule-zero notes.
- [Include/Exclude](docs/user_guides/include_exclude.md) – must-have and must-exclude lists, priority order, and conflict resolution.
- [Locks, Replace & Permalinks](docs/user_guides/locks_replace_permalinks.md) – locking cards, replacement workflow, and shareable links.
- [Partner Mechanics](docs/user_guides/partner_mechanics.md) – Partner, Background, Doctor, and Partner With flows.
- [Owned Cards](docs/user_guides/owned_cards.md) – upload formats, build modes, and library management.
- [Budget Mode](docs/user_guides/budget_mode.md) – budget cap, per-card ceiling, price data, and Card Kingdom integration.
- [Smart Land Bases](docs/user_guides/land_bases.md) – speed detection, profile selection, and slot earmarking.
- [Multi-Copy Cards](docs/user_guides/multi_copy.md) – supported archetypes, copy caps, and exclusive groups.
- [Random Build](docs/user_guides/random_build.md) – constraints, fallback cascade, seeds, and rate limiting.
- [Potential Upgrades](docs/user_guides/suggested_upgrades.md) – new cards, general upgrades, scoring formulas, and shopping cart.
- [Theme Browser](docs/user_guides/theme_browser.md) – quality badges, pool size, popularity, and editorial scoring.

### Developer references
- [Random mode developer guide](docs/random_mode/developer_guide.md) – architecture, seed infrastructure, and diagnostic tooling for the random build system.
- [Random mode diagnostics](docs/random_mode/diagnostics.md) – runtime metrics, telemetry flags, and structured log formats.
- [Web backend: error handling](docs/web_backend/error_handling.md) – structured error responses, request IDs, and logging conventions.
- [Web backend: route patterns](docs/web_backend/route_patterns.md) – HTMX conventions, partial templates, and routing standards.
- [Node dependencies](docs/NODE_DEPENDENCIES.md) – why Node/npm is present (Tailwind CSS build only; no runtime JS framework).