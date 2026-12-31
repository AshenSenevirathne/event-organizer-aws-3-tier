#!/usr/bin/env bash
# Creates the ECR repositories for the frontend and backend images.
# Safe to run again: repositories that already exist are left alone.
set -euo pipefail

# These must match "region" and "project" in infra/variables.tf.
REGION="us-east-1"
PROJECT="event-organizer"

for app in frontend backend; do
  repo="$PROJECT-$app"
  if aws ecr describe-repositories --region "$REGION" --repository-names "$repo" >/dev/null 2>&1; then
    echo "Already exists: $repo"
  else
    uri=$(aws ecr create-repository --region "$REGION" --repository-name "$repo" \
      --query repository.repositoryUri --output text)
    echo "Created: $uri"
  fi
done
