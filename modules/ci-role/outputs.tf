output "role_arn" {
  description = "Paste into the app repo's GitHub settings as variable AWS_DEPLOY_ROLE_ARN."
  value       = aws_iam_role.this.arn
}

output "role_name" {
  description = "Deploy role name."
  value       = aws_iam_role.this.name
}

output "oidc_provider_arn" {
  description = "GitHub OIDC provider ARN. Pass to other ci-role modules in the same account."
  value       = local.oidc_provider_arn
}
