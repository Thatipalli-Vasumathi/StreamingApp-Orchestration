#!/usr/bin/env bash
set -euo pipefail
NS="${NAMESPACE:-streamingapp}"
echo 'Scaling streaming service to four replicas...'
kubectl scale deployment/streaming --replicas=4 -n "$NS"
kubectl rollout status deployment/streaming -n "$NS" --timeout=180s
if [[ -n "${NEW_AUTH_TAG:-}" ]]; then
  echo "Updating auth image to tag ${NEW_AUTH_TAG}..."
  helm upgrade streamingapp "$(dirname "$0")/../helm/streamingapp" \
    --namespace "$NS" --reuse-values --set services.auth.tag="$NEW_AUTH_TAG" --wait --timeout 10m
  kubectl rollout status deployment/auth -n "$NS" --timeout=180s
fi
echo 'Self-healing demonstration: deleting one auth pod.'
POD="$(kubectl get pods -n "$NS" -l app.kubernetes.io/name=auth -o jsonpath='{.items[0].metadata.name}')"
kubectl delete pod "$POD" -n "$NS"
kubectl rollout status deployment/auth -n "$NS" --timeout=180s
kubectl get pods -n "$NS"
