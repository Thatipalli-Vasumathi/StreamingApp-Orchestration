# Build context: repository root (APP_ROOT).
FROM node:20-alpine AS build
WORKDIR /app
ARG REACT_APP_AUTH_URL=/api/auth
ARG REACT_APP_STREAMING_URL=/api/streaming
ARG REACT_APP_ADMIN_URL=/api/admin
ARG REACT_APP_CHAT_URL=/api/chat
ENV REACT_APP_AUTH_URL=${REACT_APP_AUTH_URL} \
    REACT_APP_STREAMING_URL=${REACT_APP_STREAMING_URL} \
    REACT_APP_ADMIN_URL=${REACT_APP_ADMIN_URL} \
    REACT_APP_CHAT_URL=${REACT_APP_CHAT_URL}
COPY frontend/package*.json ./
RUN if [ -f package-lock.json ]; then npm ci; else npm install; fi
COPY frontend/ .
RUN npm run build && if [ -d dist ]; then cp -r dist /tmp/site; else cp -r build /tmp/site; fi

FROM nginx:1.27-alpine
COPY docker/nginx-spa.conf /etc/nginx/conf.d/default.conf
COPY --from=build /tmp/site/ /usr/share/nginx/html/
EXPOSE 80
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 CMD wget -q -O /dev/null http://127.0.0.1/ || exit 1
