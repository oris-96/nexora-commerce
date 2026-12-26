FROM node:26-bookworm-slim@sha256:91800df00693b328158b9ed5ed77eb28d63afdba500fed37789eed57dc17e214 AS build

WORKDIR /app

COPY package.json package-lock.json ./

RUN npm ci

COPY tsconfig.json ./
COPY src ./src

RUN npm run build \
    && npm prune --omit=dev


FROM cgr.dev/chainguard/node:latest@sha256:707831aeb4f176a0acc04436a846375386fed235be646d51828ba1cce53afa52

WORKDIR /app

ENV NODE_ENV=production
ENV PORT=8080

COPY --from=build --chown=65532:65532 /app/node_modules ./node_modules
COPY --from=build --chown=65532:65532 /app/dist ./dist
COPY --from=build --chown=65532:65532 /app/package.json ./package.json

USER 65532:65532

EXPOSE 8080

CMD ["dist/index.js"]

# Temporary independent qualification validation.
