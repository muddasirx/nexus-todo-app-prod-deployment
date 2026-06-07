##############################################################################
# outputs.tf
##############################################################################

output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer — open this in your browser"
  value       = "http://${aws_lb.main.dns_name}"
}

output "ecr_repository_url" {
  description = "ECR repository URL — used in GitLab CI/CD to push images"
  value       = aws_ecr_repository.app.repository_url
}

output "ecs_cluster_name" {
  description = "ECS cluster name — used in GitLab CI/CD deploy step"
  value       = aws_ecs_cluster.main.name
}

output "ecs_service_name" {
  description = "ECS service name — used in GitLab CI/CD deploy step"
  value       = aws_ecs_service.app.name
}

output "rds_endpoint" {
  description = "RDS MySQL endpoint (hostname only)"
  value       = aws_db_instance.main.address
  sensitive   = true
}

output "db_secret_arn" {
  description = "ARN of the Secrets Manager secret holding the DB password"
  value       = aws_secretsmanager_secret.db_password.arn
}

output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.main.id
}
