locals {
  tags = merge(var.tags, {
    managed_by = "devez"
    purpose    = "placeholder"
  })
}

# ---------------------------------------------------------------------------
# One repo per AWS account. Every new Lambda is created from the image in it,
# so `tofu apply` never waits on a real code push. CI replaces it on first deploy.
# ---------------------------------------------------------------------------

resource "aws_ecr_repository" "this" {
  name = var.repository_name

  # A tag always means one exact build.
  image_tag_mutability = "IMMUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = local.tags
}

resource "aws_ecr_lifecycle_policy" "this" {
  repository = aws_ecr_repository.this.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the last 5 placeholder versions"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 5
      }
      action = { type = "expire" }
    }]
  })
}
