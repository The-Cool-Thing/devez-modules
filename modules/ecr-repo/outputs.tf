output "repository_name" {
  description = "Full repo name: {app}/{env}/{name}."
  value       = aws_ecr_repository.this.name
}

output "repository_url" {
  description = "URL CI pushes images to."
  value       = aws_ecr_repository.this.repository_url
}

output "repository_arn" {
  description = "ARN, for IAM policies."
  value       = aws_ecr_repository.this.arn
}
