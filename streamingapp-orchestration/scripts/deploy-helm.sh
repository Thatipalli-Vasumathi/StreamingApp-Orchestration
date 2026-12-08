#!/usr/bin/env bash
set -euo pipefail
: "${AWS_REGION:?Set AWS_REGION}"
ACCOUNT_ID="${AWS_ACCOUNT_ID:-$(aws sts get-caller-identity --query Account --output text)}"
REGISTRY="${ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"
helm upgrade --install streamingapp "$(dirname "$0")/../helm/streamingapp" \
  --namespace streamingapp --create-namespace \
  --set global.registry="$REGISTRY" \
  --set global.awsRegion="$AWS_REGION" \
  --set config.awsRegion="$AWS_REGION" \
  --set ingress.host="${INGRESS_HOST:-streamingapp.local}" \
  --set services.auth.tag="${IMAGE_TAG:-1.0.0}" \
  --set services.streaming.tag="${IMAGE_TAG:-1.0.0}" \
  --set services.admin.tag="${IMAGE_TAG:-1.0.0}" \
  --set services.chat.tag="${IMAGE_TAG:-1.0.0}" \
  --set services.frontend.tag="${IMAGE_TAG:-1.0.0}" \
  -f "${VALUES_FILE:-values-private.yaml}" \
  --wait --timeout 10m
