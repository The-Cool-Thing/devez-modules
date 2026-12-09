variable "app" {
  description = "App name, e.g. mytickits."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,19}$", var.app))
    error_message = "app must be lowercase letters, digits or dashes, 2-20 chars."
  }
}

variable "env" {
  description = "Environment: dev or prd."
  type        = string

  validation {
    condition     = contains(["dev", "prd"], var.env)
    error_message = "env must be dev or prd."
  }
}

variable "name" {
  description = "Function name from devez.yaml. The Lambda is named {app}-{env}-{name}."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,29}$", var.name))
    error_message = "name must be lowercase letters, digits or dashes, max 30 chars."
  }
}

variable "initial_image_uri" {
  description = "Image the Lambda is CREATED with, usually the placeholder module's image_uri. Only used on first create: after that CI deploys the real code and Terraform ignores the image."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}\\.dkr\\.ecr\\.[a-z0-9-]+\\.amazonaws\\.com/.+[:@].+$", var.initial_image_uri))
    error_message = "initial_image_uri must be an ECR image URI with a tag or digest, e.g. <account>.dkr.ecr.<region>.amazonaws.com/devez/placeholder:v1"
  }
}

variable "architecture" {
  description = "CPU type. Must match how the image was built."
  type        = string
  default     = "arm64"

  validation {
    condition     = contains(["arm64", "x86_64"], var.architecture)
    error_message = "architecture must be arm64 or x86_64."
  }
}

variable "memory" {
  description = "Memory in MB. CPU scales with it."
  type        = number
  default     = 256
}

variable "timeout" {
  description = "Max run time in seconds."
  type        = number
  default     = 10
}

variable "reserved_concurrency" {
  description = "Guaranteed concurrent runs. null = share the account pool."
  type        = number
  default     = null
}

variable "env_vars" {
  description = "Plain (non-secret) environment variables."
  type        = map(string)
  default     = {}
}

variable "log_retention_days" {
  description = "How long to keep logs. null = 14 days in dev, 90 in prd."
  type        = number
  default     = null
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
