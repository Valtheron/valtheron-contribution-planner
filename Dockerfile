# --- Build Stage ---
FROM node:20 AS builder

WORKDIR /build

# Copy dependency files
COPY package.json package-lock.json ./

# Install all dependencies (including devDependencies for build step)
RUN npm ci

# Copy application source code
COPY . .

# Build client and bundle backend server
RUN npm run build

# Install production-only dependencies in a separate directory
WORKDIR /prod-deps
COPY package.json package-lock.json ./
RUN npm ci --omit=dev


# --- Runtime Stage ---
FROM node:20-slim AS runner

# Create non-root system user and group matching deployment spec
RUN groupadd -r -g 20001 valtheron && \
    useradd -r -u 10001 -g valtheron valtheron

WORKDIR /app

# Copy production assets and dependencies from builder stage
COPY --from=builder --chown=valtheron:valtheron /build/dist ./dist
COPY --from=builder --chown=valtheron:valtheron /build/package.json ./package.json
COPY --from=builder --chown=valtheron:valtheron /prod-deps/node_modules ./node_modules

# Create persistent storage directory for SQLite/JSON databases and audit logs
RUN mkdir -p /app/data && chown -R valtheron:valtheron /app/data

# Run container as non-root user
USER 10001

# Default environment configuration
ENV NODE_ENV=production
ENV PORT=3000
ENV JSON_DATABASE_PATH=/app/data/database.json
ENV DATABASE_URL=file:/app/data/valtheron_dev.db

# Expose server ingress port
EXPOSE 3000

# Execute server bundle
CMD ["node", "dist/server.cjs"]
