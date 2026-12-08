#!/usr/bin/env bash
set -euo pipefail
NS="${NAMESPACE:-streamingapp}"
echo '== Workloads =='
kubectl get deploy,statefulset,pods,svc,ingress,pvc -n "$NS"
echo '== Wait for deployments =='
for name in auth streaming admin chat frontend; do
  kubectl rollout status "deployment/$name" -n "$NS" --timeout=180s
done
kubectl rollout status statefulset/mongo -n "$NS" --timeout=180s
if [[ -n "${APP_URL:-}" ]]; then
  echo "== HTTP smoke test: $APP_URL =="
  curl --fail --silent --show-error "$APP_URL/health" >/dev/null || curl --fail --silent --show-error "$APP_URL/" >/dev/null
  echo 'Ingress returned a successful HTTP response.'
else
  echo 'Set APP_URL=https://your-host to run an external HTTP test.'
fi
