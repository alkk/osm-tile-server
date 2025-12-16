#!/bin/bash

set -euo pipefail

cd "$(dirname "$0")/.."

STYLE_DIR="styles/osm-bright"

if [ -d "$STYLE_DIR" ] && [ -f "$STYLE_DIR/style.json" ]; then
    echo "Styles already downloaded; doing nothing"
    exit 0
fi

mkdir -p styles
git clone --depth 1 https://github.com/openmaptiles/osm-bright-gl-style.git "$STYLE_DIR"
if [ ! -f "$STYLE_DIR/style.json" ]; then
    echo "ERROR: style.json not found in repo after clone"
    exit 1
fi

# patch style.json for self-hosted usage
jq '
  .sources.openmaptiles.url = "mbtiles://{openmaptiles}" |
  .sprite = "sprite" |
  .glyphs = "{fontstack}/{range}.pbf"
' "$STYLE_DIR/style.json" > "$STYLE_DIR/style.json.tmp" && mv "$STYLE_DIR/style.json.tmp" "$STYLE_DIR/style.json"

echo "All done"
