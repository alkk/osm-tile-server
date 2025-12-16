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


echo "$(date): Starting update..."

get_mtime() {
    stat -f %m "$1" 2>/dev/null || stat -c %Y "$1"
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

    if [ -n "${CACHE_DIR:-}" ] && [ -d "$CACHE_DIR" ]; then
        echo "Clearing tile cache..."
        rm -rf "${CACHE_DIR:?}"/*
    fi

    OSM_TIMESTAMP=$(sqlite3 "$CURRENT_TILES" "SELECT value FROM metadata WHERE name='planetiler:osm:osmosisreplicationtime';" 2>/dev/null || echo "")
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
