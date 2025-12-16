#!/bin/bash

set -euo pipefail

cd "$(dirname "$0")/.."
set -a
# shellcheck disable=SC1091
source .env 2>/dev/null || true
set +a

if [ -z "${BIND_ADDR:-}" ]; then
    echo "ERROR: \$BIND_ADDR must be set"
    exit 1
fi

TILESERVER_URL="http://${BIND_ADDR}"
STYLE=osm-bright
MAX_ZOOM="${PRERENDER_MAX_ZOOM:-12}"

echo "Pre-rendering tiles z0-$MAX_ZOOM to warm nginx cache..."
echo "Target: $TILESERVER_URL"

for z in $(seq 0 "$MAX_ZOOM"); do
    max_xy=$((2**z - 1))
    echo "Zoom level $z (0-$max_xy)..."

    for x in $(seq 0 "$max_xy"); do
        for y in $(seq 0 "$max_xy"); do
            curl --silent --show-error --fail \
              -o /dev/null "$TILESERVER_URL/styles/$STYLE/$z/$x/$y.png" \
              -o /dev/null "$TILESERVER_URL/styles/$STYLE/256/$z/$x/$y.png" \
              -o /dev/null "$TILESERVER_URL/styles/$STYLE/512/$z/$x/$y.png"
        done
    done
done

echo "Pre-rendering complete - tiles cached by nginx"
