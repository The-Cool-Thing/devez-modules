locals {
  function_name = "${var.app}-${var.env}-${var.name}"
  secrets_path  = "/${var.app}/${var.env}/${var.name}"
  log_retention = coalesce(var.log_retention_days, var.env == "prd" ? 90 : 14)

  tags = merge(var.tags, {
    app        = var.app
    env        = var.env
    function   = var.name
    managed_by = "devez"
  })
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# ---------------------------------------------------------------------------
# Image: on first create, use the newest image in the repo.
# After that, CI deploys new images and Terraform ignores the image (see lifecycle below).
# ---------------------------------------------------------------------------

data "aws_ecr_repository" "this" {
  name = var.ecr_repository_name
}

data "aws_ecr_image" "latest" {
  repository_name = var.ecr_repository_name
  most_recent     = true
}

# ---------------------------------------------------------------------------
# Logs: created before the Lambda, so we control retention.
# ---------------------------------------------------------------------------

resource "aws_cloudwatch_log_group" "this" {
  name              = "/aws/lambda/${local.function_name}"
  retention_in_days = local.log_retention
  tags              = local.tags
}

# ---------------------------------------------------------------------------
# IAM role: the function can only write its own logs and read its own secrets.
# ---------------------------------------------------------------------------

resource "aws_iam_role" "this" {
  name = "${local.function_name}-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = local.tags
}

resource "aws_iam_role_policy" "this" {
  name = "least-privilege"
  role = aws_iam_role.this.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "WriteOwnLogs"
        Effect   = "Allow"
        Action   = ["logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "${aws_cloudwatch_log_group.this.arn}:*"
      },
      {
        Sid      = "ReadOwnSecrets"
        Effect   = "Allow"
        Action   = ["ssm:GetParameter", "ssm:GetParameters", "ssm:GetParametersByPath"]
        Resource = "arn:aws:ssm:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:parameter${local.secrets_path}/*"
      }
    ]
  })
}

# ---------------------------------------------------------------------------
# The Lambda.
# ---------------------------------------------------------------------------

resource "aws_lambda_function" "this" {
  function_name = local.function_name
  role          = aws_iam_role.this.arn

  package_type  = "Image"
  image_uri     = "${data.aws_ecr_repository.this.repository_url}@${data.aws_ecr_image.latest.image_digest}"
  architectures = [var.architecture]

  memory_size                    = var.memory
  timeout                        = var.timeout
  reserved_concurrent_executions = coalesce(var.reserved_concurrency, -1)

  # Every change creates a numbered version, so the `live` alias can point at an exact one.
  publish = true

  environment {
    variables = merge(var.env_vars, {
      DEVEZ_APP          = var.app
      DEVEZ_ENV          = var.env
      DEVEZ_SECRETS_PATH = local.secrets_path
    })
  }

  tags = local.tags

  lifecycle {
    # CI owns the code. Terraform must never roll it back to the image picked at creation.
    ignore_changes = [image_uri]
  }

  depends_on = [aws_cloudwatch_log_group.this, aws_iam_role_policy.this]
}

# ---------------------------------------------------------------------------
# `live` alias: what API Gateway calls. Moving it = deploy or rollback.
# ---------------------------------------------------------------------------

resource "aws_lambda_alias" "live" {
  name             = "live"
  function_name    = aws_lambda_function.this.function_name
  function_version = aws_lambda_function.this.version
}
