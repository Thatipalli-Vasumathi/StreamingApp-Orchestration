#!/usr/bin/env bash
set -euo pipefail
: "${AWS_REGION:?Set AWS_REGION}"
: "${APP_ROOT:?Set APP_ROOT to the root of your StreamingApp source checkout}"
ACCOUNT_ID="${AWS_ACCOUNT_ID:-$(aws sts get-caller-identity --query Account --output text)}"
TAG="${IMAGE_TAG:-1.0.0}"
REGISTRY="${ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$REGISTRY"

build_backend() {
  local service="$1" image="$2" port="$3"
  test -f "$APP_ROOT/backend/$service/package.json" || { echo "Missing backend/$service/package.json" >&2; exit 1; }
  docker build --pull -f "$(dirname "$0")/../docker/backend.Dockerfile" \
    --build-arg SERVICE_DIR="$service" --build-arg SERVICE_PORT="$port" \
    -t "$REGISTRY/$image:$TAG" "$APP_ROOT"
  docker push "$REGISTRY/$image:$TAG"
}
build_backend authService streaming-auth 3001
build_backend streamingService streaming-stream 3002
build_backend adminService streaming-admin 3003
build_backend chatService streaming-chat 3004

test -f "$APP_ROOT/frontend/package.json" || { echo "Missing frontend/package.json" >&2; exit 1; }
docker build --pull -f "$(dirname "$0")/../docker/frontend.Dockerfile" \
  -t "$REGISTRY/streaming-frontend:$TAG" "$APP_ROOT"
docker push "$REGISTRY/streaming-frontend:$TAG"
echo "All five images pushed with tag $TAG to $REGISTRY"
