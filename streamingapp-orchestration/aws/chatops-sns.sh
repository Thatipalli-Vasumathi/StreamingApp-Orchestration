#!/usr/bin/env bash
set -euo pipefail
: "${AWS_REGION:?Set AWS_REGION}"
TOPIC_NAME="${SNS_TOPIC_NAME:-streamingapp-deployments}"
TOPIC_ARN=$(aws sns create-topic --name "$TOPIC_NAME" --region "$AWS_REGION" --query TopicArn --output text)
echo "SNS topic: $TOPIC_ARN"
if [[ -n "${ALERT_EMAIL:-}" ]]; then
  aws sns subscribe --topic-arn "$TOPIC_ARN" --protocol email --notification-endpoint "$ALERT_EMAIL" --region "$AWS_REGION"
  echo 'Confirm the subscription using the email sent by AWS.'
fi
echo 'For Slack/Teams, configure AWS Chatbot (now AWS Chatbot integration in the console) for this SNS topic and the target channel.'
