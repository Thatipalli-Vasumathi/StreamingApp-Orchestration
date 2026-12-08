# StreamingApp deployment runbook

## 1. Source and prerequisites

Fork `UnpredictablePrashant/StreamingApp` to your GitHub account. Clone your fork and place this overlay at the repository root. The assignment guide describes four Node services in `backend/` and a React frontend in `frontend/`. Confirm those exact directories exist.

Required tools: Docker Engine/Desktop, AWS CLI v2, `eksctl`, `kubectl`, Helm 3, Git, `curl`, and a GitHub account. For local testing, a Kubernetes cluster such as Kind/Minikube is acceptable per the guide; the graded project additionally requests AWS EKS.

```bash
docker version
aws --version
eksctl version
kubectl version --client
helm version
```

## 2. Build and publish five images

The images are versioned as `1.0.0` for a manual run or `1.0.<Jenkins build number>` in Jenkins. The five names are `streaming-auth`, `streaming-stream`, `streaming-admin`, `streaming-chat`, and `streaming-frontend`.

ECR workflow:

```bash
export AWS_REGION=ap-south-1
export APP_ROOT="$HOME/StreamingApp"
export IMAGE_TAG=1.0.0
export AWS_ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
bash scripts/create-ecr-repos.sh
bash scripts/build-and-push-ecr.sh
```

Docker Hub deliverable from the assignment guide:

```bash
export DOCKERHUB_USER=your-dockerhub-username
bash scripts/build-and-push-dockerhub.sh
```

The Dockerfiles expect `npm start` in each backend package and a React build script in frontend. If a service uses a different start command or has native dependencies, adapt the Dockerfile to its actual `package.json` and lockfile. The frontend Dockerfile supports CRA `build/` and Vite `dist/` output and supplies `REACT_APP_AUTH_URL`, `REACT_APP_STREAMING_URL`, `REACT_APP_ADMIN_URL`, and `REACT_APP_CHAT_URL` build arguments with relative-path defaults. Confirm the frontend source actually reads these names; if it uses different constants (for example in `urls.js`), update that file/build args to match. The source repository could not be inspected while preparing this overlay.

## 3. AWS environment and EKS

Create an IAM principal/role with least-privilege permissions for EKS, EC2/VPC, ECR, CloudWatch and IAM role passing. Do not paste credentials into source files. Configure a profile or role:

```bash
aws configure --profile streamingapp
export AWS_PROFILE=streamingapp
export AWS_REGION=ap-south-1
export EKS_CLUSTER_NAME=streamingapp-eks
bash aws/create-eks.sh
aws eks update-kubeconfig --region "$AWS_REGION" --name "$EKS_CLUSTER_NAME"
kubectl get nodes
```

The included `eksctl` script creates a managed two-node `t3.medium` node group with autoscaling bounds 2–4. This is a lab starting point; check current EKS Kubernetes versions and pricing before running. Delete the cluster after assessment to avoid ongoing charges:

```bash
eksctl delete cluster --name "$EKS_CLUSTER_NAME" --region "$AWS_REGION"
```

## 4. Ingress controller

The chart uses the `nginx` IngressClass. Install ingress-nginx:

```bash
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx
helm repo update
helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx --create-namespace
kubectl get svc -n ingress-nginx
```

On EKS, the ingress-nginx Service may provision a cloud load balancer. For a production AWS setup, consider AWS Load Balancer Controller and change `ingress.className` plus annotations accordingly.

## 5. Configure secrets and install Helm chart

Create a local `values-private.yaml` and never commit it. Replace the sample values with strong secrets. Use Secrets Manager/External Secrets or CSI in production. AWS access key values are optional and intentionally blank by default; prefer IAM Roles for Service Accounts (IRSA) or EKS Pod Identity for S3 access.

```yaml
secrets:
  jwtSecret: "GENERATE_A_LONG_RANDOM_SECRET"
  awsAccessKeyId: ""
  awsSecretAccessKey: ""
  mongoRootUsername: "streamingadmin"
  mongoRootPassword: "GENERATE_A_STRONG_PASSWORD"
```

Set `INGRESS_HOST` to a DNS name that resolves to the Ingress load balancer, or use `streamingapp.local` for a local cluster and add a hosts-file entry. Set the actual health endpoints in `values.yaml` if the service root path is not a successful unauthenticated HTTP endpoint.

```bash
export INGRESS_HOST=streamingapp.example.com
export IMAGE_TAG=1.0.0
helm lint helm/streamingapp
helm template streamingapp helm/streamingapp -f values-private.yaml
bash scripts/deploy-helm.sh
```

For the ECR registry, `scripts/deploy-helm.sh` discovers the AWS account ID and uses `${ACCOUNT}.dkr.ecr.${AWS_REGION}.amazonaws.com`.

## 6. Path routing

The Ingress exposes one host and routes:

| Path | Service | Port | Function |
|---|---|---:|---|
| `/` | frontend-svc | 80 | React SPA |
| `/api/auth` | auth-svc | 3001 | Login/register/JWT |
| `/api/streaming` | streaming-svc | 3002 | Catalogue/playback |
| `/api/admin` | admin-svc | 3003 | Uploads/curation |
| `/api/chat` | chat-svc | 3004 | REST + Socket.IO/WebSocket |

The guide specifies path-based routing. The chart does not strip prefixes. If the application expects routes without `/api/<service>`, add the correct ingress rewrite annotation/rules and test it. Socket.IO's configured path must match the Ingress route; confirm the app's client and server both use the same path.

## 7. Scaling and rolling updates

All Deployments use `maxUnavailable: 0` and `maxSurge: 1` as required by the guide. Scale a workload:

```bash
kubectl scale deployment/streaming --replicas=4 -n streamingapp
kubectl rollout status deployment/streaming -n streamingapp
kubectl get pods -n streamingapp -l app.kubernetes.io/name=streaming
```

Update a backend image by changing the Helm value:

```bash
helm upgrade streamingapp helm/streamingapp -n streamingapp --reuse-values \
  --set services.auth.tag=1.0.1 --wait
kubectl rollout status deployment/auth -n streamingapp
```

For the self-healing demonstration:

```bash
POD=$(kubectl get pods -n streamingapp -l app.kubernetes.io/name=auth -o jsonpath='{.items[0].metadata.name}')
kubectl delete pod "$POD" -n streamingapp
kubectl get pods -n streamingapp -w
```

## 8. Jenkins CI pipeline

The graded PDF provides a shared academic Jenkins URL and also lists installing Jenkins on EC2. Use the instructor-provided shared instance if that is the intended environment; if the rubric strictly requires your own EC2 Jenkins host, provision a separate controller. Do not store the sample shared-instance login in this repository or expose it in screenshots.

1. Install Docker, AWS CLI and Helm on the Jenkins agent (or use a properly configured Docker-capable agent).
2. Install Git, Pipeline, Credentials Binding and the AWS Credentials plugin.
3. Add Jenkins credential ID `aws-ecr` as an AWS credential with ECR/EKS permissions. Configure job environment variables `AWS_REGION`, `EKS_CLUSTER_NAME`, `INGRESS_HOST`, `HELM_VALUES_FILE` as needed.
4. Create a Pipeline job from SCM and point it to `jenkins/Jenkinsfile` (or copy it to root as `Jenkinsfile`).
5. Configure GitHub webhook to trigger push events; `githubPush()` is enabled in the Jenkinsfile.
6. Set `DEPLOY_TO_EKS=true` only after kubeconfig/cluster access and a private Helm values file are configured on the agent. Otherwise the pipeline builds and pushes images only.

The pipeline creates ECR repos if missing, builds and pushes all five images, and optionally deploys the Helm release. Never put AWS keys in Jenkinsfile text.

## 9. CloudWatch and logging

Enable the `amazon-cloudwatch-observability` EKS add-on or install the CloudWatch agent and Fluent Bit using the AWS-supported method for your cluster. Give the add-on role only the required CloudWatch permissions. Confirm metrics in Container Insights and application logs in CloudWatch Logs. Configure alarms for node CPU/memory, pod restarts, unavailable replicas and ingress/load-balancer 5xx. Route alarms through SNS; optional Slack/Teams delivery can be configured using AWS Chatbot.

## 10. Validation checklist

```bash
kubectl get pods,svc,ingress,pvc -n streamingapp
kubectl get deploy -n streamingapp
bash scripts/smoke-test.sh
```

Functional tests required by the assignment guide:

- [ ] All Pods Running/Ready at desired replica count.
- [ ] Register and log in through the Ingress host; confirm a valid JWT.
- [ ] Upload a small video and thumbnail using the admin dashboard.
- [ ] Browse catalogue and play the uploaded video.
- [ ] Open two browser tabs and confirm chat messages broadcast between them.
- [ ] Delete one application Pod and verify its Deployment recreates it.
- [ ] Scale a Deployment and confirm readiness/rollout.
- [ ] Perform an image-tag update and capture successful rollout status.

The generic smoke script checks readiness and optionally the external HTTP endpoint. It cannot create an account, upload media, validate JWT semantics, play a video or test Socket.IO without the application's actual API contract and test credentials. Complete those UI tests manually and capture screenshots.

## 11. Evidence to submit

The guide asks for a public GitHub repository containing the Helm chart, Docker Hub links for all five images, exact README install commands, a screenshot/clip of `kubectl get pods,svc,ingress -A`, a screenshot of login/upload/chat across two tabs, and a one-paragraph production-improvements note. The graded project also asks for architecture, deployment steps, configuration/scripts, CI/CD, EKS and CloudWatch documentation, plus a text/Word/PDF file containing the repository URL for Vlearn.
