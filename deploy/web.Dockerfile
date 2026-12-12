# ---- dashboard build -------------------------------------------------------
FROM node:22-alpine AS build
WORKDIR /app

# optional registry override for networks where registry.npmjs.org is slow/blocked
ARG NPM_REGISTRY=""
ENV NPM_CONFIG_FETCH_RETRIES=5 \
    NPM_CONFIG_FETCH_RETRY_MINTIMEOUT=10000 \
    NPM_CONFIG_FETCH_RETRY_MAXTIMEOUT=60000

COPY frontend/package.json frontend/package-lock.json ./
RUN if [ -n "$NPM_REGISTRY" ]; then npm config set registry "$NPM_REGISTRY"; fi \
    && npm ci --no-audit --no-fund

COPY frontend/ ./
RUN npm run build

# ---- edge server -----------------------------------------------------------
FROM caddy:2.9-alpine
COPY deploy/Caddyfile /etc/caddy/Caddyfile
COPY deploy/entrypoint.sh /usr/local/bin/nexa-entrypoint.sh
RUN chmod +x /usr/local/bin/nexa-entrypoint.sh
COPY --from=build /app/dist /srv
EXPOSE 80 443 443/udp
ENTRYPOINT ["/usr/local/bin/nexa-entrypoint.sh"]
