#!/bin/bash

set -euo pipefail

cd "$(dirname "$0")/.."
set -a
# shellcheck disable=SC1091
source .env 2>/dev/null || true
set +a

required_vars=(PBF_DIR PBF_FILE TILES_DIR PLANETILER_DIR PLANETILER_MEMORY)
for var in "${required_vars[@]}"; do
    if [ -z "${!var:-}" ]; then
        echo "ERROR: \$$var is not set"
        exit 1
    fi
done

PBF_PATH="${PBF_DIR}/${PBF_FILE}"
mkdir -p "$TILES_DIR" "$PLANETILER_DIR"
touch "$TILES_DIR/last-updated.json"

if [ ! -f "$PBF_PATH" ]; then
    echo "ERROR: input PBF file not found at $PBF_PATH"
    echo "Download from https://download.geofabrik.de/ or https://planet.openstreetmap.org/pbf/"
    exit 1
fi

./scripts/download-style.sh

cat <<__END
Next steps:

1. Generate tiles from PBF (will take time!): ./scripts/update.sh"
2. Start the server: docker compose up -d"
3. (Optional) Pre-render tiles: ./scripts/prerender.sh"
4. Set up daily cron: 0 2 * * * cd $(pwd) && ./scripts/update.sh"
__END
