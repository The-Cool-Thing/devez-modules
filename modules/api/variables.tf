variable "app" {
  description = "App name, e.g. mytickits."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,19}$", var.app))
    error_message = "app must be lowercase letters, digits or dashes, 2-20 chars."
  }
}

variable "env" {
  description = "Environment: dev or prd. Also used as the stage name in the URL."
  type        = string

  validation {
    condition     = contains(["dev", "prd"], var.env)
    error_message = "env must be dev or prd."
  }
}

variable "routes" {
  description = "One entry per function. Usually built from devez.yaml + lambda-function outputs."
  type = map(object({
    route            = string # e.g. "GET /tickets/{id}"
    function_name    = string # lambda-function output
    alias_name       = string # lambda-function output, "live"
    alias_invoke_arn = string # lambda-function output
    throttle = optional(object({
      rate  = number
      burst = number
    }))
  }))

  validation {
    condition     = length(var.routes) > 0
    error_message = "At least one route is required."
  }

  validation {
    condition     = alltrue([for r in var.routes : can(regex("^(GET|POST|PUT|PATCH|DELETE|ANY) /[A-Za-z0-9/{}+_.-]*$", r.route))])
    error_message = "Each route must look like 'GET /path' with method GET, POST, PUT, PATCH, DELETE or ANY."
  }
}

variable "throttle" {
  description = "Default throttle for every route (requests/second and burst)."
  type = object({
    rate  = number
    burst = number
  })
  default  = { rate = 100, burst = 200 }
  nullable = false
}

variable "waf" {
  description = "WAF settings."
  type = object({
    enabled       = optional(bool, true)    # false = no WAF at all (saves its fixed monthly cost)
    ip_rate_limit = optional(number, 1000)  # requests per IP per 5 minutes
    common_rules  = optional(bool, true)    # AWS managed common attack rules
    bot_control   = optional(bool, false)   # AWS Bot Control (extra cost)
  })
  default  = {}
  nullable = false
}

variable "tags" {
  description = "Extra tags."
  type        = map(string)
  default     = {}
}
