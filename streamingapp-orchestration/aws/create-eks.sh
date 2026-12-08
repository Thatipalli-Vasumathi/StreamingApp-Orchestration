#!/usr/bin/env bash
set -euo pipefail
: "${AWS_REGION:?Set AWS_REGION, e.g. ap-south-1}"
CLUSTER="${EKS_CLUSTER_NAME:-streamingapp-eks}"
# Lab-sized managed node group. Adjust instance type/count for budget and workload.
eksctl create cluster \
  --name "$CLUSTER" \
  --region "$AWS_REGION" \
  --managed \
  --nodegroup-name streamingapp-ng \
  --node-type t3.medium \
  --nodes 2 \
  --nodes-min 2 \
  --nodes-max 4 \
  --with-oidc
aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER"
kubectl get nodes
