##############################################################################
# variables.tf
##############################################################################

variable "aws_region" {
  description = "AWS region to deploy resources into"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Short name used as prefix for all resources"
  type        = string
  default     = "nexus-tasks"
}

variable "environment" {
  description = "Deployment environment (prod / staging)"
  type        = string
  default     = "prod"
}

# ── VPC ─────────────────────────────────────────────────────────────────────
variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for the two public subnets (ALB)"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_app_subnet_cidrs" {
  description = "CIDR blocks for the two private app subnets (ECS)"
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24"]
}

variable "private_db_subnet_cidrs" {
  description = "CIDR blocks for the two private DB subnets (RDS)"
  type        = list(string)
  default     = ["10.0.21.0/24", "10.0.22.0/24"]
}

variable "availability_zones" {
  description = "AZs to deploy subnets into (must have at least 2)"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

# ── App ──────────────────────────────────────────────────────────────────────
variable "app_port" {
  description = "Port the container listens on"
  type        = number
  default     = 3000
}

variable "app_cpu" {
  description = "Fargate task CPU units (256 = 0.25 vCPU)"
  type        = number
  default     = 256
}

variable "app_memory" {
  description = "Fargate task memory in MiB"
  type        = number
  default     = 512
}

# ── ECS Scaling ─────────────────────────────────────────────────────────────
variable "ecs_desired_count" {
  description = "Desired number of ECS tasks"
  type        = number
  default     = 1
}

variable "ecs_min_count" {
  description = "Minimum number of ECS tasks"
  type        = number
  default     = 1
}

variable "ecs_max_count" {
  description = "Maximum number of ECS tasks"
  type        = number
  default     = 3
}

variable "scale_out_cpu_threshold" {
  description = "CPU % that triggers scaling out"
  type        = number
  default     = 50
}

# ── RDS ──────────────────────────────────────────────────────────────────────
variable "db_name" {
  description = "MySQL database name"
  type        = string
  default     = "tododb"
}

variable "db_username" {
  description = "MySQL master username"
  type        = string
  default     = "todo_admin"
}

variable "db_password" {
  description = "MySQL master password (store in CI variable, not in code!)"
  type        = string
  sensitive   = true
  # Pass via: TF_VAR_db_password=... or -var='db_password=...'
}

variable "db_instance_class" {
  description = "RDS instance type"
  type        = string
  default     = "db.t3.micro"
}

variable "db_allocated_storage" {
  description = "RDS allocated storage in GiB"
  type        = number
  default     = 20
}
