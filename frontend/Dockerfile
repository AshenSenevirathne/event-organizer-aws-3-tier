# ---- Build stage ----
FROM node:24-alpine AS build
WORKDIR /app
# Copy only the package files first, so Docker can reuse this step when just the code changes
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
# Turn the React code into plain HTML, CSS and JavaScript in /app/dist
RUN npm run build

# ---- Production stage ----
# Node isn't needed any more: nginx serves the finished files
FROM nginx:1.30-alpine AS production

# Default backend address; override it when the container runs
ENV BACKEND_URL=http://backend:5000

# The nginx image fills in environment variables in templates at startup
COPY nginx.conf.template /etc/nginx/templates/default.conf.template
# Take only the finished files from the build stage
COPY --from=build /app/dist /usr/share/nginx/html

# Let the non-root nginx user write its config, cache and PID file
RUN touch /run/nginx.pid && \
    chown -R nginx:nginx /etc/nginx/conf.d /var/cache/nginx /run/nginx.pid

# Run as a normal user, so a bug in nginx does less harm
USER nginx

# Only documents the port; it must match "listen" in the nginx config
EXPOSE 8080
# Keep nginx in the foreground, because the container stops when this command ends
CMD ["nginx", "-g", "daemon off;"]
