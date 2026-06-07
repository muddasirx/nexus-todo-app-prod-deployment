##############################################################################
# ecr.tf — Elastic Container Registry
##############################################################################

resource "aws_ecr_repository" "app" {
  name                 = var.project_name
  image_tag_mutability = "MUTABLE"   # allows the 'latest' tag to be overwritten

  image_scanning_configuration {
    scan_on_push = true   # auto-scan images for CVEs on push
  }

  tags = { Name = var.project_name }
}

# ── Lifecycle Policy — keep only the 10 most recent images ────────────────────
resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep last 10 images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = 10
        }
        action = { type = "expire" }
      }
    ]
  })
}
