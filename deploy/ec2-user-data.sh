#!/bin/bash -xe

# Configurable (override via EC2 user-data env vars if desired)
ECR_REPO="${ECR_REPO:-hello-nj}"
IMAGE_TAG="${IMAGE_TAG:-latest}"
CONTAINER_NAME="${CONTAINER_NAME:-hello-nj}"
HOST_PORT="${HOST_PORT:-80}"

# Discover region and account from instance metadata if not provided
IID_DOC="$(curl -s http://169.254.169.254/latest/dynamic/instance-identity/document || true)"
AWS_REGION="${AWS_REGION:-$(echo "$IID_DOC" | sed -n 's/.*"region" *: *"\([^"]*\)".*/\1/p') }"
AWS_ACCOUNT_ID="${AWS_ACCOUNT_ID:-$(echo "$IID_DOC" | sed -n 's/.*"accountId" *: *"\([^"]*\)".*/\1/p') }"

if [ -z "$AWS_REGION" ] || [ -z "$AWS_ACCOUNT_ID" ]; then
  echo "AWS_REGION/AWS_ACCOUNT_ID not set and could not auto-detect. Set them as env vars."
  exit 1
fi

# Install Docker, AWS CLI, jq (Amazon Linux 2 / 2023 / Ubuntu)
if command -v yum >/dev/null 2>&1; then
  yum update -y
  yum install -y docker jq awscli
  systemctl enable docker
  systemctl start docker
elif command -v dnf >/dev/null 2>&1; then
  dnf -y update
  dnf install -y docker jq awscli
  systemctl enable docker
  systemctl start docker
elif command -v apt-get >/dev/null 2>&1; then
  apt-get update -y
  apt-get install -y docker.io jq awscli
  systemctl enable docker
  systemctl start docker || service docker start || true
else
  echo "Unsupported package manager."
  exit 1
fi

# Login to ECR
if aws --version 2>&1 | grep -q 'aws-cli/2'; then
  aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com"
else
  $(aws ecr get-login --no-include-email --region "$AWS_REGION")
fi

IMAGE_URI="$AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/$ECR_REPO:$IMAGE_TAG"
docker pull "$IMAGE_URI"

# Replace existing container if present
if [ "$(docker ps -aq -f name=^/${CONTAINER_NAME}$)" ]; then
  docker rm -f "$CONTAINER_NAME" || true
fi

docker run -d --name "$CONTAINER_NAME" -p "${HOST_PORT}:80" --restart unless-stopped "$IMAGE_URI"

docker ps


