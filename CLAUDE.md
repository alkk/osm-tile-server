# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Self-hosted OpenStreetMap tile server serving vector (PBF) and raster (PNG) tiles for full planet data. Uses Docker Compose orchestration with four services: Planetiler for tile generation, TileServer GL for serving, nginx for caching rendered tiles, and a lightweight osm-updater container for applying daily OSM diffs.

## Common Commands

```bash
# Initial setup (validates files, downloads style, applies diffs, generates tiles)
./scripts/init.sh

# Start tile server
docker compose up -d

# Generate tiles manually
docker compose --profile generate run --rm planetiler

# Apply daily OSM updates (run via cron)
./scripts/update.sh

# Pre-render PNG cache for zoom 0-12
./scripts/prerender.sh

# Download OSM Bright style
./scripts/download-style.sh
```

## Architecture

**Request Flow:**
```
Client → nginx (:8080, cache) → tileserver-gl (:8080) → mbtiles → render PNG
```

**Services (compose.yaml):**
- `planetiler` - Tile generator from OSM PBF, used for both initial generation and updates (profile: `generate`)
- `tileserver-gl` - Internal tileserver, serves vector tiles and renders PNG
- `ingress` - nginx caching proxy for rendered tiles
- `osm-updater` - Lightweight container applying daily OSM diffs via pyosmium (profile: `update`)

**Update Pipeline (also used for initial generation):**
1. `osm-updater` container applies diffs to PBF file via pyosmium
2. `planetiler` service generates tiles to `tiles-new.mbtiles` (skipped if no diffs and tiles exist)
3. Host script atomically swaps new tiles with current (`tiles.mbtiles`)
4. Host script reloads tileserver-gl (SIGHUP) and waits until it serves the new tiles
5. Host script clears nginx cache
6. Optional PNG pre-rendering for z0-z12

## Key Files

- `compose.yaml` - Service orchestration with profiles
- `.env` / `.env.example` - Configuration (PBF_DIR, PBF_FILE, directories, memory)
- `config/nginx/nginx.conf` - Caching proxy configuration
- `config/tileserver/config.json` - TileServer GL configuration
- `osm-updater/apply-diffs.sh` - Applies OSM diffs via pyosmium
- `osm-updater/Dockerfile` - Lightweight osm-updater container (pyosmium only)
- `.github/workflows/` - CI/CD (shellcheck, hadolint, docker build)

## Data Structure

```
data/
├── osm/                         # OSM PBF files (mounted for updates)
├── tiles/
│   ├── tiles.mbtiles            # Generated vector tiles (fixed name)
│   └── last-updated.json        # OSM timestamp for /health/last-updated
├── cache/                       # nginx tile cache
└── planetiler/                  # Planetiler workspace + sources
```

## Environment Variables

- `PBF_DIR` - Directory containing OSM PBF file (e.g., ./data/osm)
- `PBF_FILE` - OSM PBF filename (e.g., planet.osm.pbf)
- `TILES_DIR` - Generated mbtiles directory
- `PLANETILER_DIR` - Planetiler workspace directory
- `CACHE_DIR` - nginx cache directory
- `BIND_ADDR` - Server bind address (e.g., 127.0.0.1:8080)
- `PLANETILER_MEMORY` - Memory for generation (e.g., 32g)
- `PLANETILER_NODEMAP_TYPE` - Planetiler nodemap type (unset: Planetiler default, `compact` since 0.12.0; or `array`)
- `DIFF_SIZE_MB` - Max diff download size in MB for pyosmium (default: 4096)
- `RUNTIME_USER` - Container runtime user UID:GID (e.g., 101:990)
- `PRERENDER` - Enable PNG pre-rendering after updates (default: false)
- `PRERENDER_MAX_ZOOM` - Max zoom level for pre-rendering (default: 12)

## Monitoring

- `/health` - TileServer GL health check (proxied)
- `/health/last-updated` - OSM data freshness timestamp (JSON)

Example response for `/health/last-updated`:
```json
{"osm_timestamp":"2025-12-08T21:20:45Z"}
```

The `osm_timestamp` is extracted from Planetiler's metadata and represents the OSM replication timestamp of the source data, not when the update process ran.

## Planetiler Memory

Planetiler needs free RAM of at least 0.5x the PBF file size.

The `PLANETILER_NODEMAP_TYPE` env var selects the node location index:
- `compact` (default) - ~45GB of temp disk for planet data, suits regional extracts too
- `array` - ~115GB for planet data, faster only with `--storage=ram` (compose.yaml uses `mmap`)

## Development

**Linting (via GitHub Actions):**
- `shellcheck` - Bash script linting (scripts/)
- `hadolint` - Dockerfile linting (osm-updater/)

**Manual validation:**
```bash
bash -n scripts/*.sh              # Validate script syntax
docker compose config             # Validate compose file
```
