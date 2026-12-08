# CloudWatch monitoring and centralized logging

For EKS, the recommended AWS-native path is **CloudWatch Container Insights** with the CloudWatch Observability EKS add-on (or the CloudWatch agent + Fluent Bit). Container Insights collects cluster/node/pod metrics; Fluent Bit forwards container stdout/stderr to CloudWatch Logs.

Example add-on install (check current AWS region/cluster compatibility first):

```bash
aws eks create-addon --cluster-name "$EKS_CLUSTER_NAME" \
  --addon-name amazon-cloudwatch-observability --region "$AWS_REGION"
```

Ensure the add-on's service account/Pod Identity or IRSA role has the AWS-managed CloudWatch observability permissions. Create alarms in CloudWatch for node CPU/memory, pod restart count, deployment availability and ALB/Ingress 5xx. Configure alarm actions to an SNS topic. The `cloudwatch-agent-config.json` is a starting configuration for host metrics and container log collection; use the EKS add-on's supported configuration mechanism for your cluster version rather than applying it blindly as a standalone DaemonSet.

Useful checks:

```bash
aws logs describe-log-groups --log-group-name-prefix /aws/containerinsights
aws cloudwatch list-metrics --namespace ContainerInsights
```
