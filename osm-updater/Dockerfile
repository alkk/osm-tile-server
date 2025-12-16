FROM debian:13-slim

LABEL org.opencontainers.image.source https://github.com/alkk/osm-tile-server

RUN apt-get update && apt-get install -y --no-install-recommends \
  pyosmium \
  && rm -rf /var/lib/apt/lists/*

COPY --chmod=755 apply-diffs.sh /usr/local/bin/

WORKDIR /data

CMD ["/usr/local/bin/apply-diffs.sh"]
