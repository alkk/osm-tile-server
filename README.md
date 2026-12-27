# OSM Tile Server

Self-hosted OpenStreetMap tile server with nginx caching and automated daily updates.

## Architecture

### Services

- **tileserver-gl**: Serves vector and raster tiles
  - Serves tiles from mbtiles format
  - Provides both vector tiles and rendered PNG tiles
  - Configurable styles (default: OSM Bright)

- **ingress**: Caching proxy (nginx)
  - Caches rendered PNG tiles to disk
  - Cache is automatically cleared on tile updates
  - Proxies to internal tileserver-gl

- **osm-updater**: Daily update service (profile: `update`)
  - Lightweight Debian-based container with pyosmium
  - Applies OSM diffs using pyosmium-up-to-date

- **planetiler**: Initial tile generation from OSM PBF data (profile: `generate`)
  - Uses onthegomap/planetiler for fast tile generation
  - Runs once during setup to create initial mbtiles file

## Setup

### Prerequisites

- Docker and Docker Compose
- `sqlite3` command-line tool on the host
- 64GB+ RAM recommended for planet-scale data
- 400GB+ disk space for planet data + tiles + temp

### Initial Setup

1. Download OSM data:

```bash
mkdir -p data/osm

# full planet
curl -L -o data/osm/planet.osm.pbf https://planet.openstreetmap.org/pbf/planet-latest.osm.pbf

# or just single country / region
curl -L -o data/osm/latvia.osm.pbf https://download.geofabrik.de/europe/latvia-latest.osm.pbf
```

2. Configure environment:

```bash
cp .env.example .env
vim .env
```

3. Run initial setup:

```bash

./scripts/init.sh
./scripts/update.sh
```

### Starting the Server

```bash
docker compose up -d
```

Access at `http://localhost:8080` (or your configured BIND_ADDR address).

### Daily Updates

Set up cron job on host:

```bash
crontab -e
```

Add line (runs daily at 2 AM):
```
0 2 * * * cd /path/to/osm-tile-server && ./scripts/update.sh
```

## Monitoring

### Health Endpoints

- **`/health`** - TileServer GL health check (proxied through nginx)
- **`/health/last-updated`** - OSM data freshness timestamp

Example response for `/health/last-updated`:
```json
{"osm_timestamp":"2025-12-08T21:20:45Z"}
```

The `osm_timestamp` represents the OSM replication timestamp of the source data, not when the update process ran.

## Scripts

### scripts/init.sh

First-time setup script:

- Check .env
- Checks for required files
- Downloads OSM Bright style and patch it

### scripts/update.sh

Daily update script (run via cron):

- Starts updater container to apply diffs and regenerate tiles
- Atomically swaps new tiles with current tiles
- Reloads the tile server and waits until it serves the new tiles
- Clears nginx cache
- Optional: Pre-renders PNG tiles if PRERENDER=true

### scripts/download-style.sh

Downloads OSM Bright GL style from openmaptiles repository and patch it to work locally.

### scripts/prerender.sh

Pre-renders PNG tiles for zoom levels 0-12:

- Sends requests to tileserver to warm nginx cache

## License

This project configuration is provided as-is. See individual component licenses:

- Planetiler: Apache 2.0
- TileServer GL: BSD
- nginx: BSD
- OpenStreetMap data: ODbL
- OSM Bright style: BSD 3-Clause (code) + CC-BY 4.0 (design) - see [styles/osm-bright/LICENSE.md](styles/osm-bright/LICENSE.md)
- Fonts (from [openmaptiles/fonts](https://github.com/openmaptiles/fonts)): OFL or Apache 2.0
  - Noto Sans, Open Sans, PT Sans, Roboto, Metropolis
