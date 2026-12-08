# StreamingApp — Container Orchestration, Scaling & CI/CD

This repository is an **infrastructure/deployment overlay** for the Hero Vired StreamingApp assignment. It implements the five application workloads (authService, streamingService, adminService, chatService, frontend), MongoDB persistence, Kubernetes resources, Helm packaging, Ingress, ECR/Jenkins CI, EKS setup, CloudWatch guidance, smoke tests and submission documentation.

> **Important source boundary:** the assignment PDFs identify the upstream application as `https://github.com/UnpredictablePrashant/StreamingApp`, but the source repository was not available in this execution environment. This package therefore does not pretend to contain or modify the MERN application source. Add this overlay to your fork of that repository. The Dockerfiles assume the paths shown in the assignment guide (`backend/<service>` and `frontend`) and a Node.js `package.json` in each service directory. Confirm each service's actual start script, health endpoint, environment variable names and frontend API configuration before deploying.

## Contents

- `docker/`: production-oriented backend and React/Nginx Dockerfiles plus Nginx SPA config
- `helm/streamingapp/`: complete Helm chart with Deployments, Services, ConfigMap, Secret, MongoDB StatefulSet/PVC and Ingress
- `jenkins/Jenkinsfile`: build and push all five images to ECR
- `aws/`: ECR repository creation, EKS cluster configuration and CloudWatch setup notes
- `scripts/`: local image build/push, Helm deployment, smoke tests and scale/rollout demonstrations
- `monitoring/`: CloudWatch Container Insights and Fluent Bit setup guidance
- `docs/`: architecture, deployment runbook and validation checklist

## Architecture

```mermaid
flowchart TB
  U[Browser / User] --> I[Ingress: one host]
  I --> F[frontend-svc :80]
  I --> A[auth-svc :3001]
  I --> S[streaming-svc :3002]
  I --> AD[admin-svc :3003]
  I --> C[chat-svc :3004 / WebSocket]
  A --> M[(MongoDB StatefulSet + PVC)]
  S --> M
  AD --> M
  C --> M
  F -. API calls .-> A
  F -. API calls .-> S
  F -. API calls .-> AD
  F -. WebSocket .-> C
```

## Quick start (after adding the overlay to the upstream app)

1. Fork and clone the upstream repository; copy this overlay into its root (or keep this folder beside it and set `APP_ROOT`).
2. Install Docker, AWS CLI v2, `kubectl`, `eksctl`, Helm 3 and `jq`.
3. Configure AWS credentials using `aws configure` or an approved role. Never commit real credentials.
4. Set environment variables:

```bash
export AWS_REGION=ap-south-1
export AWS_ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
export EKS_CLUSTER_NAME=streamingapp-eks
export APP_ROOT=/path/to/your/StreamingApp
export IMAGE_TAG=1.0.0
```

5. Create ECR repositories and build/push images:

```bash
bash scripts/create-ecr-repos.sh
bash scripts/build-and-push-ecr.sh
```

6. Create EKS and connect kubectl:

```bash
bash aws/create-eks.sh
aws eks update-kubeconfig --region "$AWS_REGION" --name "$EKS_CLUSTER_NAME"
```

7. Install an Ingress controller (AWS Load Balancer Controller or ingress-nginx). For the generic NGINX Ingress chart used here:

```bash
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update
helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx --create-namespace
```

8. Create a namespace and Kubernetes secret values. Prefer AWS Secrets Manager + External Secrets/CSI or IRSA in production. For a basic lab deployment, create a local values override (do not commit it):

```yaml
secrets:
  jwtSecret: "REPLACE_WITH_LONG_RANDOM_VALUE"
  awsAccessKeyId: ""       # Prefer IRSA; leave blank when not required
  awsSecretAccessKey: ""   # Prefer IRSA; leave blank when not required
  mongoRootUsername: "streamingadmin"
  mongoRootPassword: "REPLACE_WITH_STRONG_PASSWORD"
```

9. Install the app (set your Docker Hub/ECR image registry and host):

```bash
helm upgrade --install streamingapp helm/streamingapp \
  --namespace streamingapp --create-namespace \
  --set global.registry="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com" \
  --set ingress.host="streamingapp.example.com" \
  -f values-private.yaml
```

10. Validate:

```bash
kubectl get pods,svc,ingress,pvc -n streamingapp
bash scripts/smoke-test.sh
```

See `docs/DEPLOYMENT.md` for complete instructions and troubleshooting.

## Image build assumptions

The guide states the application has five Dockerfiles already. The included templates can be copied into the corresponding application directories or used with `docker build -f` and their service directory as context. They require each backend package to expose a production start script (`npm start`) and listen on `0.0.0.0` at its documented port. If the upstream repository has different commands, update the Dockerfiles rather than changing application behavior blindly.

## ECR vs Docker Hub

The orchestration guide asks for Docker Hub images tagged `1.0.x`; the graded project asks for dedicated ECR repositories. This package supports both workflows. The Jenkins pipeline and AWS scripts publish to ECR for the graded AWS deployment. For the guide's Docker Hub deliverable, use `scripts/build-and-push-dockerhub.sh` and provide your own Docker Hub username.

## Security

- Do not commit `.env`, kubeconfig, AWS keys, JWT secrets, or private Helm values.
- Use Jenkins Credentials (`aws-ecr` as AWS credentials and `git-credentials` as needed), not plaintext credentials.
- Use IAM roles for EC2/Jenkins and EKS workloads where possible; avoid static AWS keys in Kubernetes Secrets.
- Restrict security groups, enable TLS, use private subnets for worker nodes, and use managed MongoDB for production.

## What is not pre-verified

No AWS account, Jenkins controller, GitHub fork, Docker Hub account, ECR repository, or Kubernetes cluster is accessible from this package-generation environment. Therefore image pushes, EKS provisioning, Jenkins execution, application login/upload/chat, CloudWatch alarms and screenshots must be performed in your own accounts. The included scripts and manifests are deployment artifacts, not evidence that those remote actions have already succeeded.
