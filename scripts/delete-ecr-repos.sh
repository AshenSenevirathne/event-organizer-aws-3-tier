#!/usr/bin/env bash
# Deletes the ECR repositories and every image in them.
# Run "terraform destroy" in infra/ first, because it looks up these images.
set -euo pipefail

# These must match create-ecr-repos.sh.
REGION="us-east-1"
PROJECT="event-organizer"

for app in frontend backend; do
  repo="$PROJECT-$app"
  if error=$(aws ecr delete-repository --region "$REGION" --repository-name "$repo" --force 2>&1 >/dev/null); then
    echo "Deleted: $repo"
  elif [[ "$error" == *RepositoryNotFoundException* ]]; then
    echo "Not found: $repo"
  else
    echo "$error" >&2
    exit 1
  fi
done
