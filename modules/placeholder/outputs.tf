output "repository_name" {
  description = "ECR repo name."
  value       = aws_ecr_repository.this.name
}

output "repository_url" {
  description = "Where to push the placeholder image."
  value       = aws_ecr_repository.this.repository_url
}

output "image_uri" {
  description = "Image new Lambdas start from. Pass to lambda-function as initial_image_uri."
  value       = "${aws_ecr_repository.this.repository_url}:${var.image_tag}"
}
