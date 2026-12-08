output "function_name" {
  description = "Lambda name: {app}-{env}-{name}."
  value       = aws_lambda_function.this.function_name
}

output "function_arn" {
  description = "Lambda ARN (unqualified)."
  value       = aws_lambda_function.this.arn
}

output "alias_name" {
  description = "Alias the API calls."
  value       = aws_lambda_alias.live.name
}

output "alias_arn" {
  description = "ARN of the live alias. Used for invoke permissions."
  value       = aws_lambda_alias.live.arn
}

output "alias_invoke_arn" {
  description = "Invoke ARN of the live alias. Used by the api module for the route integration."
  value       = aws_lambda_alias.live.invoke_arn
}

output "role_arn" {
  description = "Execution role ARN."
  value       = aws_iam_role.this.arn
}

output "log_group_name" {
  description = "CloudWatch log group."
  value       = aws_cloudwatch_log_group.this.name
}

output "secrets_path" {
  description = "SSM path the function can read secrets from."
  value       = local.secrets_path
}
