#!/bin/bash

set -euo pipefail

cd "$(dirname "$0")/.."
set -a
# shellcheck disable=SC1091
source .env 2>/dev/null || true
set +a

if [ -z "${PBF_DIR:-}" ] || [ -z "${PBF_FILE:-}" ] || [ -z "${TILES_DIR:-}" ]; then
    echo "ERROR: \$PBF_DIR, \$PBF_FILE, and \$TILES_DIR must be set"
    exit 1
fi

NEW_TILES="$TILES_DIR/tiles-new.mbtiles"
CURRENT_TILES="$TILES_DIR/tiles.mbtiles"
PBF_PATH="$PBF_DIR/$PBF_FILE"

if [ ! -f "$PBF_PATH" ]; then
    echo "ERROR: input PBF file not found at $PBF_PATH"
    echo "Download from https://download.geofabrik.de/ or https://planet.openstreetmap.org/pbf/"
    exit 1
fi

if ! command -v sqlite3 >/dev/null; then
    echo "ERROR: sqlite3 is not installed"
    exit 1
fi

echo "$(date): Starting update..."

get_mtime() {
    stat -f %m "$1" 2>/dev/null || stat -c %Y "$1"
}

served_timestamp() {
    docker compose exec -T tileserver-gl node -e "
        const get = path => fetch('http://localhost:8080' + path).then(r => r.ok ? r : Promise.reject(r.status));
        get('/health')
            .then(() => get('/data/openmaptiles.json'))
            .then(r => r.json())
            .then(j => console.log(j['planetiler:osm:osmosisreplicationtime']))
            .catch(() => process.exit(1));
    " 2>/dev/null
}

# tileserver-gl keeps the replaced mbtiles file open and serves old tiles until it reloads
reload_tileserver() {
    if [ -z "$(docker compose ps --status running -q tileserver-gl)" ]; then
        return
    fi

    echo "Reloading tileserver..."
    docker compose kill -s SIGHUP tileserver-gl
    for _ in $(seq 60); do
        if [ "$(served_timestamp)" = "$OSM_TIMESTAMP" ]; then
            echo "Tileserver serves new tiles"
            return
        fi
        sleep 2
    done
    echo "ERROR: tileserver does not serve new tiles after reload"
    exit 1
}

echo "Applying OSM diffs..."
BEFORE_MTIME=$(get_mtime "$PBF_PATH")
docker compose --profile update run --rm osm-updater
AFTER_MTIME=$(get_mtime "$PBF_PATH")

if [ "$BEFORE_MTIME" = "$AFTER_MTIME" ] && [ -f "$CURRENT_TILES" ]; then
    echo "$(date): No new diffs available, skipping tile regeneration"
    exit 0
fi

echo "Regenerating tiles..."
TILES_OUTPUT=tiles-new.mbtiles docker compose --profile generate run --rm planetiler

echo "Swapping tiles..."
if [ -f "$NEW_TILES" ]; then
    mv "$NEW_TILES" "$CURRENT_TILES"
    echo "Tiles swapped successfully"

    OSM_TIMESTAMP=$(sqlite3 "$CURRENT_TILES" "SELECT value FROM metadata WHERE name='planetiler:osm:osmosisreplicationtime';" 2>/dev/null || echo "")
    reload_tileserver

    if [ -n "${CACHE_DIR:-}" ] && [ -d "$CACHE_DIR" ]; then
        echo "Clearing tile cache..."
        rm -rf "${CACHE_DIR:?}"/*
    fi

    if [ -n "$OSM_TIMESTAMP" ]; then
        echo "{\"osm_timestamp\":\"$OSM_TIMESTAMP\"}" > "$TILES_DIR/last-updated.json"
        echo "Status updated: $OSM_TIMESTAMP"
    fi
else
    echo "ERROR: New tiles not generated"
    exit 1
fi

if [ "${PRERENDER:-false}" = "true" ]; then
    if [ -x "./scripts/prerender.sh" ]; then
        echo "Pre-rendering z0-12..."
        ./scripts/prerender.sh
    fi
fi

echo "$(date): Update complete"
