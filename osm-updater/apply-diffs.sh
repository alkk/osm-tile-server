#!/bin/bash
set -euo pipefail

if [ -z "${PBF_PATH:-}" ]; then
    echo "Error: PBF_PATH environment variable must be set"
    exit 1
fi

DIFF_SIZE="${DIFF_SIZE_MB:-4096}"

echo "$(date): Applying OSM diffs to $PBF_PATH..."

while true; do
    set +e
    pyosmium-up-to-date -v --size "$DIFF_SIZE" "$PBF_PATH"
    rc=$?
    set -e

    if [ $rc -eq 0 ]; then
        echo "$(date): Fully synced"
        break
    elif [ $rc -eq 1 ]; then
        echo "$(date): More diffs available, continuing..."
    else
        echo "$(date): Error applying diffs (exit code $rc)"
        exit $rc
    fi
done
