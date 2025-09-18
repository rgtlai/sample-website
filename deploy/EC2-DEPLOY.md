## Deploy the Nginx site to EC2

### 1) Build and push the image to ECR (from your local dev machine)

```bash
REGION="us-east-1"                  # change if needed
REPO="hello-nj"                     # ECR repo name
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

aws ecr create-repository --repository-name "$REPO" --region "$REGION" || true

docker build -t "$REPO:latest" ..
aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "$ACCOUNT_ID.dkr.ecr.$REGION.amazonaws.com"
docker tag "$REPO:latest" "$ACCOUNT_ID.dkr.ecr.$REGION.amazonaws.com/$REPO:latest"
docker push "$ACCOUNT_ID.dkr.ecr.$REGION.amazonaws.com/$REPO:latest"
```

### 2) Launch an EC2 instance

- AMI: Amazon Linux 2 (or Amazon Linux 2023)
- Instance profile (IAM role): attach `AmazonEC2ContainerRegistryReadOnly`
- Security Group: allow inbound TCP 80 from your IP (or 0.0.0.0/0 for public)
- User data: paste the contents of `deploy/ec2-user-data.sh` as-is (it auto-detects region/account).

Optional overrides in user data (first lines before the rest of the script):

```bash
ECR_REPO=hello-nj
IMAGE_TAG=latest
HOST_PORT=80
CONTAINER_NAME=hello-nj
# AWS_REGION and AWS_ACCOUNT_ID are auto-detected but can be set explicitly if needed
```

### 3) Verify

- After instance boots, open `http://<ec2-public-ip>/` and you should see: HELLO THERE FROM NJ
- On the instance: `docker ps` should show the running container.

### Troubleshooting

- If `docker pull` fails with permission denied, ensure the instance role has `AmazonEC2ContainerRegistryReadOnly` and the region matches your ECR repo.
- If the site isn’t reachable, check the Security Group allows inbound port 80 and that the instance is in a public subnet with a route to an Internet Gateway.


