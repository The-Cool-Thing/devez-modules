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
  description = "Image name. The repo is created as {app}/{env}/{name}."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]+([._/-][a-z0-9]+)*$", var.name))
    error_message = "name must be a valid lowercase ECR repo name."
  }
}

variable "keep_last" {
  description = "How many images to keep. Older ones are deleted. Keep this above how far back you'd ever roll back."
  type        = number
  default     = 30
}

variable "force_delete" {
  description = "Allow deleting the repo even if it still has images. Keep false for prd."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
