locals {
  name = "${var.app}-${var.env}"

  tags = merge(var.tags, {
    app        = var.app
    env        = var.env
    managed_by = "devez"
  })

  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region

  oidc_provider_arn = var.create_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : var.oidc_provider_arn

  # GitHub has two subject formats:
  #   classic   (repos created before mid-2026): repo:<owner>/<repo>
  #   immutable (newer repos, or opted in):      repo:<owner>@<owner_id>/<repo>@<repo_id>
  # The immutable one can't be hijacked by someone recreating a repo with the same name.
  use_immutable_subject = var.github_owner_id != null && var.github_repository_id != null
  repo_owner            = split("/", var.github_repository)[0]
  repo_name             = split("/", var.github_repository)[1]

  subject_prefix = (local.use_immutable_subject
    ? "repo:${local.repo_owner}@${var.github_owner_id}/${local.repo_name}@${var.github_repository_id}"
    : "repo:${var.github_repository}"
  )

  trusted_subjects = [for b in var.branches : "${local.subject_prefix}:ref:refs/heads/${b}"]
}

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# ---------------------------------------------------------------------------
# GitHub as a trusted login (OIDC). One per AWS account.
# ---------------------------------------------------------------------------

resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_oidc_provider ? 1 : 0

  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]

  tags = local.tags
}

# ---------------------------------------------------------------------------
# Deploy role. Only the given repo, on the given branches, can assume it.
# ---------------------------------------------------------------------------

resource "aws_iam_role" "this" {
  name                 = "${local.name}-ci-deploy"
  max_session_duration = 3600

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = local.oidc_provider_arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          # Exact match: this repo, these branches. Nothing else.
          "token.actions.githubusercontent.com:sub" = local.trusted_subjects
        }
      }
    }]
  })

  tags = local.tags

  lifecycle {
    precondition {
      condition     = var.create_oidc_provider || var.oidc_provider_arn != null
      error_message = "Set oidc_provider_arn when create_oidc_provider = false."
    }

    precondition {
      condition     = (var.github_owner_id == null) == (var.github_repository_id == null)
      error_message = "Set both github_owner_id and github_repository_id, or neither."
    }
  }
}

# ---------------------------------------------------------------------------
# What CI may do: push images for this app/env, and deploy this app/env's Lambdas.
# ---------------------------------------------------------------------------

resource "aws_iam_role_policy" "this" {
  name = "deploy"
  role = aws_iam_role.this.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "EcrLogin"
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*" # AWS doesn't allow scoping this one
      },
      {
        Sid    = "EcrPushOwnRepos"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload",
          "ecr:PutImage",
          "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer",
          "ecr:DescribeImages"
        ]
        Resource = "arn:aws:ecr:${local.region}:${local.account_id}:repository/${var.app}/${var.env}/*"
      },
      {
        Sid    = "LambdaDeployOwnFunctions"
        Effect = "Allow"
        Action = [
          "lambda:GetFunction",
          "lambda:GetFunctionConfiguration",
          "lambda:UpdateFunctionCode",
          "lambda:PublishVersion",
          "lambda:GetAlias",
          "lambda:UpdateAlias"
        ]
        Resource = [
          "arn:aws:lambda:${local.region}:${local.account_id}:function:${local.name}-*",
          "arn:aws:lambda:${local.region}:${local.account_id}:function:${local.name}-*:*"
        ]
      }
    ]
  })
}
