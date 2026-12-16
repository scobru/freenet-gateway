# Public Freenet gateway for CapRover, like try.freenet.org: a hosted-mode node that serves Freenet apps to browsers.
# Separate from freenet-node: never put your own apps' data or keys on this node.
FROM caddy:2 AS caddy
FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL https://freenet.org/install.sh -o /tmp/install.sh \
 && FREENET_INSTALL_DIR=/usr/local/bin FREENET_NO_SERVICE=1 bash /tmp/install.sh && rm /tmp/install.sh
COPY --from=caddy /usr/bin/caddy /usr/bin/caddy
# Hosted mode honors a visitor's userToken only from loopback with X-Forwarded-Proto: https, so the node listens on
# loopback and Caddy, in this same container, proxies CapRover's nginx to it.
ENV FREENET_WS_API_ADDRESS=127.0.0.1 \
    FREENET_HOSTED_MODE=true \
    HOSTED_MAX_ACTIVE_USERS=200
EXPOSE 80
COPY Caddyfile /etc/caddy/Caddyfile
COPY start.sh /start.sh
CMD ["bash", "/start.sh"]
