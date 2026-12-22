#!/usr/bin/env sh
set -e

# Download $1 to $2. Written to a temporary name first, so a failed or partial download never
# leaves an empty or truncated file that later checks would mistake for a complete one.
fetch() {
    curl -fsSL --retry 2 --max-time 300 -o "$2.part" "$1" && mv "$2.part" "$2" || { rm -f "$2.part"; return 1; }
}

# Seed default config files into /app/config if missing (handles first-run with mounted volume)
seed_defaults() {
    # Ensure base config and data directories exist
    mkdir -p /app/config /app/config/card_lists /app/config/themes /app/card_files

    # Copy pre-built similarity cache from image defaults if available, otherwise download
    if [ ! -f /app/card_files/similarity_cache.parquet ]; then
        # First try to copy from baked-in defaults (included in Docker image during CI builds)
        if [ -f /.defaults/card_files/similarity_cache.parquet ]; then
            echo "Copying pre-built similarity cache from image..."
            cp /.defaults/card_files/similarity_cache.parquet /app/card_files/ 2>/dev/null || true
            cp /.defaults/card_files/similarity_cache_metadata.json /app/card_files/ 2>/dev/null || true
        else
            # Fallback: download from GitHub similarity-cache-data branch
            echo "Downloading similarity cache from GitHub..."
            fetch https://raw.githubusercontent.com/mwisnowski/mtg_python_deckbuilder/similarity-cache-data/card_files/similarity_cache.parquet /app/card_files/similarity_cache.parquet || echo "Warning: Could not download similarity cache"
            fetch https://raw.githubusercontent.com/mwisnowski/mtg_python_deckbuilder/similarity-cache-data/card_files/similarity_cache_metadata.json /app/card_files/similarity_cache_metadata.json || true
        fi
    fi

    # Copy/download commander cache (new in M7 for fast commander lookups)
    mkdir -p /app/card_files/processed
    if [ ! -f /app/card_files/processed/commander_cards.parquet ]; then
        if [ -f /.defaults/card_files/processed/commander_cards.parquet ]; then
            echo "Copying pre-built commander cache from image..."
            cp /.defaults/card_files/processed/commander_cards.parquet /app/card_files/processed/ 2>/dev/null || true
        else
            echo "Downloading commander cache from GitHub..."
            fetch https://raw.githubusercontent.com/mwisnowski/mtg_python_deckbuilder/similarity-cache-data/card_files/processed/commander_cards.parquet /app/card_files/processed/commander_cards.parquet || echo "Warning: Could not download commander cache (will be generated during setup)"
        fi
    fi

    # Copy/download rulings cache
    if [ ! -f /app/card_files/processed/rulings_cache.json ]; then
        if [ -f /.defaults/card_files/processed/rulings_cache.json ]; then
            echo "Copying pre-built rulings cache from image..."
            cp /.defaults/card_files/processed/rulings_cache.json /app/card_files/processed/ 2>/dev/null || true
        else
            echo "Downloading rulings cache from GitHub..."
            fetch https://raw.githubusercontent.com/mwisnowski/mtg_python_deckbuilder/similarity-cache-data/card_files/processed/rulings_cache.json /app/card_files/processed/rulings_cache.json || echo "Warning: Could not download rulings cache (live Scryfall fallback will be used)"
        fi
    fi

    # Copy/download token/emblem catalog + printings index
    if [ ! -f /app/card_files/processed/tokens.parquet ]; then
        if [ -f /.defaults/card_files/processed/tokens.parquet ]; then
            echo "Copying pre-built token/emblem catalog from image..."
            cp /.defaults/card_files/processed/tokens.parquet /app/card_files/processed/ 2>/dev/null || true
        else
            echo "Downloading token/emblem catalog from GitHub..."
            fetch https://raw.githubusercontent.com/mwisnowski/mtg_python_deckbuilder/similarity-cache-data/card_files/processed/tokens.parquet /app/card_files/processed/tokens.parquet || echo "Warning: Could not download token/emblem catalog (will be generated during setup)"
        fi
    fi
    if [ ! -f /app/card_files/processed/token_printings.parquet ]; then
        if [ -f /.defaults/card_files/processed/token_printings.parquet ]; then
            echo "Copying pre-built token/emblem printings index from image..."
            cp /.defaults/card_files/processed/token_printings.parquet /app/card_files/processed/ 2>/dev/null || true
        else
            echo "Downloading token/emblem printings index from GitHub..."
            fetch https://raw.githubusercontent.com/mwisnowski/mtg_python_deckbuilder/similarity-cache-data/card_files/processed/token_printings.parquet /app/card_files/processed/token_printings.parquet || echo "Warning: Could not download token/emblem printings index (Choose Printing feature will show no token alternates)"
        fi
    fi

    # Copy from baked-in defaults if targets are missing
    if [ -d "/.defaults/config" ]; then
        # deck.json
        [ -f /app/config/deck.json ] || cp "/.defaults/config/deck.json" "/app/config/deck.json" 2>/dev/null || true
        # brackets.yml (power brackets) if present
        [ -f /app/config/brackets.yml ] || { [ -f "/.defaults/config/brackets.yml" ] && cp "/.defaults/config/brackets.yml" "/app/config/brackets.yml"; } 2>/dev/null || true
        # random_theme_exclusions.yml if present
        [ -f /app/config/random_theme_exclusions.yml ] || { [ -f "/.defaults/config/random_theme_exclusions.yml" ] && cp "/.defaults/config/random_theme_exclusions.yml" "/app/config/random_theme_exclusions.yml"; } 2>/dev/null || true
        # Copy any default card list JSONs that are missing (generic loop)
        if [ -d "/.defaults/config/card_lists" ]; then
            for f in /.defaults/config/card_lists/*.json; do
                [ -f "$f" ] || continue
                base=$(basename "$f")
                [ -f "/app/config/card_lists/$base" ] || cp "$f" "/app/config/card_lists/$base" 2>/dev/null || true
            done
        fi
        # Seed theme catalog defaults (e.g., synergy pairs, clusters, whitelist)
        if [ -d "/.defaults/config/themes" ]; then
            for f in /.defaults/config/themes/*; do
                [ -e "$f" ] || continue
                base=$(basename "$f")
                dest="/app/config/themes/$base"
                if [ -d "$f" ]; then
                    if [ ! -d "$dest" ]; then
                        cp -r "$f" "$dest" 2>/dev/null || true
                    fi
                else
                    [ -f "$dest" ] || cp "$f" "$dest" 2>/dev/null || true
                fi
            done
        fi
    fi
}

seed_defaults

# Ensure we're at repo root so the `code` package resolves correctly
cd /app || exit 1

# Rebuild styles.css from tailwind.css if missing or stale.
# The code/web/static/ volume mount (local dev compose) may not have a compiled
# styles.css on a new host, or it may lag behind tailwind.css after CSS changes.
# npm/node_modules are baked into the image so this is always safe to run.
if [ ! -f /app/code/web/static/styles.css ] || [ /app/code/web/static/tailwind.css -nt /app/code/web/static/styles.css ]; then
    echo "Rebuilding styles.css from tailwind.css..."
    npm run build:css 2>/dev/null || echo "Warning: CSS build failed, styles may be missing or incomplete"
fi

# Derive APP_VERSION from pyproject.toml when not explicitly set via --build-arg/env
# (keeps docker-compose files from needing a manual version bump every release)
if [ -z "$APP_VERSION" ] || [ "$APP_VERSION" = "dev" ]; then
    PYPROJECT_VERSION=$(grep -m1 '^version' /app/pyproject.toml 2>/dev/null | sed -E 's/version[[:space:]]*=[[:space:]]*"([^"]+)"/\1/')
    [ -n "$PYPROJECT_VERSION" ] && export APP_VERSION="v${PYPROJECT_VERSION}"
fi

# Select mode: default to Web UI
MODE="${APP_MODE:-web}"

if [ "$MODE" = "cli" ]; then
    # Run the CLI (interactive menu; use DECK_MODE=headless for non-interactive)
    exec python -m code.main
fi

# Web UI (FastAPI via uvicorn)
HOST="${HOST:-0.0.0.0}"
PORT="${PORT:-8080}"
WORKERS="${WORKERS:-1}"

exec uvicorn code.web.app:app --host "$HOST" --port "$PORT" --workers "$WORKERS"
