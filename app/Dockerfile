# Base image: pinned version, small Alpine build
FROM nginx:1.27-alpine-slim

# Build-time variable for the build ID (defaults to "dev")
ARG BUILD_SHA=dev

# Copy my config and my page into the image
COPY nginx.conf /etc/nginx/nginx.conf
COPY index.html /usr/share/nginx/html/index.html

# Swap the placeholder in the page for the real build ID
RUN sed -i "s/__BUILD_SHA__/${BUILD_SHA}/g" /usr/share/nginx/html/index.html

# Run as the non-root nginx user
USER nginx

# Document the port the app listens on
EXPOSE 8080

# Docker checks every 30s that /healthz answers
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/healthz || exit 1

# Start NGINX in the foreground
CMD ["nginx", "-g", "daemon off;"]
