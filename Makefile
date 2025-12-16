all: lint

lint:
	shellcheck scripts/*
	docker run --rm -i -e HADOLINT_IGNORE=DL3008 hadolint/hadolint < osm-updater/Dockerfile

dev:
	docker buildx build --pull -t ghcr.io/alkk/osm-tile-server-updater osm-updater/

.PHONY: all local
