#!/usr/bin/env bash
# Builds the frontend and backend images and pushes them to ECR.
# Run create-ecr-repos.sh once before this.
set -euo pipefail

# These must match "region" and "project" in infra/variables.tf.
REGION="us-east-1"
PROJECT="event-organizer"

cd "$(dirname "$0")/.."

ACCOUNT=$(aws sts get-caller-identity --region "$REGION" --query Account --output text)
REGISTRY="$ACCOUNT.dkr.ecr.$REGION.amazonaws.com"

aws ecr get-login-password --region "$REGION" |
  docker login --username AWS --password-stdin "$REGISTRY"

for app in frontend backend; do
  image="$REGISTRY/$PROJECT-$app:latest"
  # ECS runs these on x86 Fargate, so build for amd64 even on an ARM Mac.
  # Without provenance, each push shows up in ECR as a single image.
  docker build --platform linux/amd64 --provenance=false -t "$image" "$app"
  docker push "$image"
done
