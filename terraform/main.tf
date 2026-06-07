##############################################################################
# main.tf — Provider & Terraform backend
##############################################################################

terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # ── Remote State (S3 + DynamoDB lock) ─────────────────────────────────────
  # Create these resources ONCE manually before running terraform init:
  #   aws s3api create-bucket --bucket <your-bucket-name> --region us-east-1
  #   aws dynamodb create-table --table-name nexus-tasks-tf-lock \
  #     --attribute-definitions AttributeName=LockID,AttributeType=S \
  #     --key-schema AttributeName=LockID,KeyType=HASH \
  #     --billing-mode PAY_PER_REQUEST
  backend "s3" {
    bucket         = "nexus-tasks-tf-state"   # ← change to your bucket name
    key            = "prod/terraform.tfstate"
    region         = "us-east-1"
    dynamodb_table = "nexus-tasks-tf-lock"
    encrypt        = true
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  }
}

# Retrieve current AWS account ID
data "aws_caller_identity" "current" {}
