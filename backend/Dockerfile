# ---- Build stage ----
FROM node:24-alpine AS build
WORKDIR /app
# Copy only the package files first, so Docker can reuse this step when just the code changes
COPY package.json package-lock.json ./
# npm ci installs the exact versions from package-lock.json
RUN npm ci --omit=dev

# ---- Production stage ----
FROM node:24-alpine AS production

# dumb-init runs as PID 1 and passes stop signals on to Node
RUN apk add --no-cache dumb-init

WORKDIR /app
# Take only the installed packages from the build stage
COPY --from=build /app/node_modules ./node_modules
COPY package.json ./
COPY src ./src

# Run as the non-root user that comes with the Node image
USER node

# Only documents the port; it doesn't open it
EXPOSE 5000
ENTRYPOINT ["dumb-init", "--"]
CMD ["node", "src/index.js"]
