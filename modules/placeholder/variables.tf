variable "repository_name" {
  description = "ECR repo for the placeholder image. One per AWS account."
  type        = string
  default     = "devez/placeholder"
}

variable "image_tag" {
  description = "Tag of the placeholder image new Lambdas start from. Push this tag once (see docs)."
  type        = string
  default     = "v1"
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
