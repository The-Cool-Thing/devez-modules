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

variable "github_repository" {
  description = "The only GitHub repo allowed to deploy, as owner/repo. e.g. The-Cool-Thing/devez-sandbox-app"
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repository))
    error_message = "github_repository must look like owner/repo."
  }
}

variable "github_owner_id" {
  description = "Numeric GitHub owner (org/user) ID. Set together with github_repository_id for repos created after mid-2026, which use GitHub's immutable subject format. Find it with: gh api repos/<owner>/<repo> --jq .owner.id"
  type        = number
  default     = null
}

variable "github_repository_id" {
  description = "Numeric GitHub repository ID. Set together with github_owner_id. Find it with: gh api repos/<owner>/<repo> --jq .id"
  type        = number
  default     = null
}

variable "branches" {
  description = "Branches allowed to deploy."
  type        = list(string)
  default     = ["main"]

  validation {
    condition     = length(var.branches) > 0
    error_message = "At least one branch is required."
  }
}

variable "create_oidc_provider" {
  description = "Create the GitHub OIDC provider. It can exist only once per AWS account: set false and pass oidc_provider_arn if it already exists."
  type        = bool
  default     = true
}

variable "oidc_provider_arn" {
  description = "Existing GitHub OIDC provider ARN. Only used when create_oidc_provider = false."
  type        = string
  default     = null
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
