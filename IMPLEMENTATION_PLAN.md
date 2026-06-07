# Nexus Tasks — Step-by-Step Implementation Plan

> **Stack:** Node.js · MySQL · Docker · AWS ECS Fargate · RDS · ALB · ECR · Terraform · GitLab CI/CD

---

## Project Structure

```
todo-app/
├── app/
│   ├── public/index.html      ← Frontend (vanilla HTML/CSS/JS)
│   ├── server.js              ← Express API + MySQL
│   ├── package.json
│   ├── Dockerfile
│   └── .dockerignore
├── terraform/
│   ├── main.tf                ← Provider + S3 backend
│   ├── variables.tf
│   ├── outputs.tf
│   ├── vpc.tf                 ← VPC, subnets, IGW, NAT GW
│   ├── security_groups.tf     ← ALB / ECS / RDS SGs
│   ├── alb.tf                 ← Application Load Balancer
│   ├── ecr.tf                 ← Container registry
│   ├── iam.tf                 ← ECS roles
│   ├── rds.tf                 ← MySQL + Secrets Manager
│   ├── ecs.tf                 ← Cluster, task def, service
│   └── autoscaling.tf         ← Step scaling (CPU ≥ 50% → +2)
├── docker-compose.yml         ← Local dev environment
└── .gitlab-ci.yml             ← Build → Push ECR → Deploy ECS
```

---

## Phase 1 — Prerequisites

### 1.1 Tools to Install Locally

```bash
# AWS CLI v2
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o awscliv2.zip
unzip awscliv2.zip && sudo ./aws/install

# Terraform >= 1.6
sudo apt-get install -y gnupg software-properties-common
wget -O- https://apt.releases.hashicorp.com/gpg | gpg --dearmor | \
  sudo tee /usr/share/keyrings/hashicorp-archive-keyring.gpg > /dev/null
echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] \
  https://apt.releases.hashicorp.com $(lsb_release -cs) main" | \
  sudo tee /etc/apt/sources.list.d/hashicorp.list
sudo apt update && sudo apt install terraform

# Docker + Docker Compose
sudo apt install docker.io docker-compose-v2 -y
sudo usermod -aG docker $USER

# Node.js 20
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo -E bash -
sudo apt install nodejs -y
```

### 1.2 AWS Setup

1. Create an AWS account if you don't have one
2. Create an IAM user with programmatic access and these policies:
   - `AmazonEC2FullAccess`
   - `AmazonECS_FullAccess`
   - `AmazonRDSFullAccess`
   - `AmazonECRFullAccess`
   - `AmazonVPCFullAccess`
   - `IAMFullAccess`
   - `SecretsManagerReadWrite`
   - `CloudWatchFullAccess`
   - `AmazonS3FullAccess`
   - `AmazonDynamoDBFullAccess`
3. Configure AWS CLI:
   ```bash
   aws configure
   # AWS Access Key ID: <your-key>
   # AWS Secret Access Key: <your-secret>
   # Default region: us-east-1
   # Output format: json
   ```

---

## Phase 2 — Test App Locally

### 2.1 Run with Docker Compose

```bash
cd todo-app
docker compose up --build
# App runs at http://localhost:3000
```

### 2.2 Test the API

```bash
# Create a task
curl -X POST http://localhost:3000/api/todos \
  -H "Content-Type: application/json" \
  -d '{"title":"Deploy to AWS","priority":"high"}'

# Get all tasks
curl http://localhost:3000/api/todos

# Toggle completion
curl -X PATCH http://localhost:3000/api/todos/1/toggle

# Delete
curl -X DELETE http://localhost:3000/api/todos/1

# Health check
curl http://localhost:3000/health
```

### 2.3 Verify everything looks good, then stop:

```bash
docker compose down
```

---

## Phase 3 — Bootstrap Terraform Backend

The S3 bucket and DynamoDB table for Terraform state must exist **before** running `terraform init`.
Create them manually (this is a one-time step):

```bash
# S3 bucket for state
aws s3api create-bucket \
  --bucket nexus-tasks-tf-state \
  --region us-east-1

# Enable versioning on the bucket
aws s3api put-bucket-versioning \
  --bucket nexus-tasks-tf-state \
  --versioning-configuration Status=Enabled

# Enable server-side encryption
aws s3api put-bucket-encryption \
  --bucket nexus-tasks-tf-state \
  --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

# DynamoDB table for state locking
aws dynamodb create-table \
  --table-name nexus-tasks-tf-lock \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region us-east-1
```

> ✅ Update `terraform/main.tf` backend block with your bucket name if different.

---

## Phase 4 — Deploy Infrastructure with Terraform

### 4.1 Initialize Terraform

```bash
cd todo-app/terraform
terraform init
```

### 4.2 Build & Push the Initial Docker Image

Before applying Terraform, we need at least one image in ECR.
First create the ECR repo alone, then push the image:

```bash
# Deploy only ECR first
terraform apply -target=aws_ecr_repository.app -auto-approve

# Get the ECR URL
ECR_URL=$(terraform output -raw ecr_repository_url)
echo "ECR URL: $ECR_URL"

# Authenticate Docker to ECR
aws ecr get-login-password --region us-east-1 | \
  docker login --username AWS --password-stdin "$ECR_URL"

# Build and push initial image
cd ../app
docker build -t "${ECR_URL}:latest" .
docker push "${ECR_URL}:latest"
cd ../terraform
```

### 4.3 Apply All Remaining Infrastructure

```bash
terraform plan -var="db_password=YourStrongP@ssword123"
terraform apply -var="db_password=YourStrongP@ssword123"
```

> ⚠️ RDS takes 5–10 minutes to provision. ECS tasks start after RDS is ready.

### 4.4 Verify Deployment

```bash
terraform output alb_dns_name
# Open the URL in a browser — your TODO app should be live!
```

---

## Phase 5 — Set Up GitLab Repository & CI/CD

### 5.1 Create GitLab Repository

```bash
# Option A: via GitLab UI
# Go to https://gitlab.com → New project → Create blank project → "nexus-tasks"

# Option B: via GitLab API (with a personal access token)
curl -X POST "https://gitlab.com/api/v4/projects" \
  -H "PRIVATE-TOKEN: <your-token>" \
  -H "Content-Type: application/json" \
  -d '{"name":"nexus-tasks","visibility":"private"}'
```

### 5.2 Push Code to GitLab

```bash
cd todo-app

# Initialize git
git init
git add .
git commit -m "feat: initial commit — Nexus Tasks TODO app"

# Add GitLab remote and push
git remote add origin git@gitlab.com:<your-username>/nexus-tasks.git
git branch -M main
git push -u origin main
```

### 5.3 Add CI/CD Variables in GitLab

Go to: **GitLab project → Settings → CI/CD → Variables → Add variable**

| Variable | Value | Protected | Masked |
|---|---|---|---|
| `AWS_ACCESS_KEY_ID` | Your IAM access key | ✓ | ✓ |
| `AWS_SECRET_ACCESS_KEY` | Your IAM secret | ✓ | ✓ |
| `AWS_DEFAULT_REGION` | `us-east-1` | ✓ | ✗ |
| `ECR_REPO_URI` | output of `terraform output ecr_repository_url` | ✓ | ✗ |
| `ECS_CLUSTER` | output of `terraform output ecs_cluster_name` | ✓ | ✗ |
| `ECS_SERVICE` | output of `terraform output ecs_service_name` | ✓ | ✗ |

### 5.4 Trigger the First Pipeline

```bash
# Make a small change to trigger the pipeline
echo "# Nexus Tasks" >> README.md
git add README.md
git commit -m "ci: trigger first pipeline"
git push
```

Go to **GitLab → CI/CD → Pipelines** to watch the build → push → deploy stages.

---

## Phase 6 — Verify the Full Setup

### 6.1 Check ECS Service

```bash
# List running tasks
aws ecs list-tasks \
  --cluster nexus-tasks-cluster \
  --service-name nexus-tasks-service

# Describe service
aws ecs describe-services \
  --cluster nexus-tasks-cluster \
  --services nexus-tasks-service \
  --query 'services[0].{status:status,running:runningCount,desired:desiredCount,pending:pendingCount}'
```

### 6.2 Check ALB Health

```bash
aws elbv2 describe-target-health \
  --target-group-arn $(aws elbv2 describe-target-groups \
    --names nexus-tasks-tg \
    --query 'TargetGroups[0].TargetGroupArn' \
    --output text)
```

### 6.3 View Container Logs

```bash
aws logs tail /ecs/nexus-tasks --follow
```

### 6.4 Test Auto Scaling

```bash
# Simulate high CPU (from inside container using stress tool, or a load test)
# Install Apache Bench: sudo apt install apache2-utils
ALB_URL=$(cd terraform && terraform output -raw alb_dns_name)

# Send 10,000 requests with 100 concurrent users
ab -n 10000 -c 100 "${ALB_URL}/api/todos"

# Watch scaling in another terminal
watch -n 5 'aws ecs describe-services \
  --cluster nexus-tasks-cluster \
  --services nexus-tasks-service \
  --query "services[0].{running:runningCount,desired:desiredCount}"'
```

When CPU hits 50%, you should see running count go from 1 → 3 within ~2 minutes.

---

## Phase 7 — Making App Changes (CI/CD in Action)

```bash
# Edit the app (e.g., change a color in index.html)
vim app/public/index.html

# Commit and push
git add .
git commit -m "feat: update UI colors"
git push

# Watch the pipeline: GitLab → CI/CD → Pipelines
# The pipeline will:
#   1. Build a new Docker image
#   2. Tag it with the commit SHA + 'latest'
#   3. Push both tags to ECR
#   4. Register a new ECS task definition revision
#   5. Update the ECS service (rolling update, zero downtime)
#   6. Wait for deployment stability
```

---

## Architecture Diagram

```
┌──────────────────────────────── AWS ────────────────────────────────────────┐
│                                                                              │
│  ┌─────────────────────────────── VPC (10.0.0.0/16) ─────────────────────┐  │
│  │                                                                         │  │
│  │  PUBLIC SUBNETS (10.0.1.0/24, 10.0.2.0/24)                            │  │
│  │  ┌──────────────────────────────────────────────────────────────────┐  │  │
│  │  │              Application Load Balancer (ALB)                     │  │  │
│  │  │         Port 80 → Target Group → ECS Tasks                      │  │  │
│  │  └──────────────────────────────────────────────────────────────────┘  │  │
│  │        ↑ Internet                          NAT Gateway (outbound)       │  │
│  │                                                                         │  │
│  │  PRIVATE APP SUBNETS (10.0.11.0/24, 10.0.12.0/24)                     │  │
│  │  ┌──────────────────────────────────────────────────────────────────┐  │  │
│  │  │                    ECS Fargate Tasks                             │  │  │
│  │  │   ┌─────────┐   ┌─────────┐   ┌─────────┐                      │  │  │
│  │  │   │  Task 1 │   │  Task 2 │   │  Task 3 │  (desired=1, max=3)  │  │  │
│  │  │   │  :3000  │   │  :3000  │   │  :3000  │  Auto Scales on      │  │  │
│  │  │   └─────────┘   └─────────┘   └─────────┘  CPU ≥ 50%           │  │  │
│  │  └────────────────────────┬─────────────────────────────────────────┘  │  │
│  │                           ↓ MySQL :3306                                 │  │
│  │  PRIVATE DB SUBNETS (10.0.21.0/24, 10.0.22.0/24)                      │  │
│  │  ┌──────────────────────────────────────────────────────────────────┐  │  │
│  │  │                    RDS MySQL 8.0                                  │  │  │
│  │  │              (only reachable from ECS SG)                        │  │  │
│  │  └──────────────────────────────────────────────────────────────────┘  │  │
│  └─────────────────────────────────────────────────────────────────────────┘  │
│                                                                              │
│  ECR (Container Registry)   Secrets Manager (DB pwd)   CloudWatch (logs)    │
└──────────────────────────────────────────────────────────────────────────────┘

CI/CD Flow (GitLab):
  git push main → Build image → Push to ECR → Update ECS task def → Rolling deploy
```

---

## Cost Estimate (us-east-1)

| Resource | Config | ~Monthly Cost |
|---|---|---|
| ECS Fargate (1 task) | 0.25 vCPU, 512 MB, 24/7 | ~$9 |
| RDS MySQL | db.t3.micro, 20 GB gp3 | ~$14 |
| ALB | ~10 GB processed | ~$18 |
| NAT Gateway | ~10 GB data | ~$32 |
| ECR | 1 GB storage | ~$0.10 |
| CloudWatch | Logs + metrics | ~$3 |
| **Total** | | **~$76/month** |

> Tip: Use `FARGATE_SPOT` for non-production tasks to cut compute cost by ~70%.

---

## Common Issues & Fixes

| Issue | Fix |
|---|---|
| `terraform init` fails | Check S3 bucket name matches `main.tf` backend block |
| ECS tasks stay in PENDING | Check RDS is healthy; check security group rules |
| Pipeline fails at push step | Verify `ECR_REPO_URI` variable has no trailing slash |
| App shows DB connection error | Verify `DB_HOST` env var = RDS endpoint; check RDS SG allows ECS SG on 3306 |
| No auto-scaling | Check CloudWatch alarm `nexus-tasks-cpu-high` is in ALARM state |
| 502 Bad Gateway | Container is unhealthy; run `aws logs tail /ecs/nexus-tasks` to debug |

---

## Clean Up (Destroy Everything)

```bash
cd terraform

# Destroy all AWS resources
terraform destroy -var="db_password=YourStrongP@ssword123"

# Manually delete S3 bucket (Terraform can't delete non-empty buckets)
aws s3 rm s3://nexus-tasks-tf-state --recursive
aws s3api delete-bucket --bucket nexus-tasks-tf-state

# Delete DynamoDB lock table
aws dynamodb delete-table --table-name nexus-tasks-tf-lock
```
