#!/usr/bin/env bash
set -euo pipefail
: "${DOCKERHUB_USER:?Set DOCKERHUB_USER}"
: "${APP_ROOT:?Set APP_ROOT to the root of your StreamingApp source checkout}"
TAG="${IMAGE_TAG:-1.0.0}"
docker login
build_backend() {
  local service="$1" image="$2" port="$3"
  docker build -f "$(dirname "$0")/../docker/backend.Dockerfile" \
    --build-arg SERVICE_DIR="$service" --build-arg SERVICE_PORT="$port" \
    -t "$DOCKERHUB_USER/$image:$TAG" "$APP_ROOT"
  docker push "$DOCKERHUB_USER/$image:$TAG"
}
build_backend authService streaming-auth 3001
build_backend streamingService streaming-stream 3002
build_backend adminService streaming-admin 3003
build_backend chatService streaming-chat 3004
docker build -f "$(dirname "$0")/../docker/frontend.Dockerfile" -t "$DOCKERHUB_USER/streaming-frontend:$TAG" "$APP_ROOT"
docker push "$DOCKERHUB_USER/streaming-frontend:$TAG"
