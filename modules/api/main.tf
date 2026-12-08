locals {
  name = "${var.app}-${var.env}"

  tags = merge(var.tags, {
    app        = var.app
    env        = var.env
    managed_by = "devez"
  })

  # Split "GET /tickets/{id}" into method and path.
  routes = {
    for k, r in var.routes : k => merge(r, {
      method = lower(split(" ", r.route)[0])
      path   = split(" ", r.route)[1]
    })
  }

  # ---------------------------------------------------------------------------
  # OpenAPI spec: the whole API in one document.
  # Any change to it changes its hash, which triggers a redeploy (see deployment).
  # ---------------------------------------------------------------------------
  openapi = {
    openapi = "3.0.1"
    info    = { title = local.name, version = "1.0" }
    paths = {
      for p in distinct([for r in local.routes : r.path]) : p => {
        for k, r in local.routes :
        (r.method == "any" ? "x-amazon-apigateway-any-method" : r.method) => {
          # Declare each {param} in the path, e.g. {id} in /tickets/{id}.
          parameters = [
            for m in regexall("\\{([A-Za-z0-9_]+)\\+?\\}", r.path) : {
              name = m[0], in = "path", required = true, schema = { type = "string" }
            }
          ]
          # Lambda proxy integration, always to the function's `live` alias.
          x-amazon-apigateway-integration = {
            type                = "aws_proxy"
            httpMethod          = "POST"
            uri                 = r.alias_invoke_arn
            passthroughBehavior = "when_no_match"
          }
        } if r.path == p
      }
    }
  }
}

# ---------------------------------------------------------------------------
# REST API, built from the OpenAPI spec.
# ---------------------------------------------------------------------------

resource "aws_api_gateway_rest_api" "this" {
  name = local.name
  body = jsonencode(local.openapi)

  endpoint_configuration {
    types = ["REGIONAL"]
  }

  tags = local.tags

  lifecycle {
    precondition {
      condition     = length(distinct([for r in local.routes : "${r.method} ${r.path}"])) == length(local.routes)
      error_message = "Two functions use the same route. Each method + path must be unique."
    }
  }
}

# ---------------------------------------------------------------------------
# Deployment = a published snapshot of the API. A new one is made whenever the
# spec changes, then the stage switches to it.
# ---------------------------------------------------------------------------

resource "aws_api_gateway_deployment" "this" {
  rest_api_id = aws_api_gateway_rest_api.this.id

  triggers = {
    redeploy = sha1(jsonencode(local.openapi))
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_stage" "this" {
  rest_api_id   = aws_api_gateway_rest_api.this.id
  deployment_id = aws_api_gateway_deployment.this.id
  stage_name    = var.env
  tags          = local.tags
}

# ---------------------------------------------------------------------------
# Throttling: a default for all routes, plus per-route overrides.
# ---------------------------------------------------------------------------

resource "aws_api_gateway_method_settings" "default" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  stage_name  = aws_api_gateway_stage.this.stage_name
  method_path = "*/*"

  settings {
    throttling_rate_limit  = var.throttle.rate
    throttling_burst_limit = var.throttle.burst
  }
}

resource "aws_api_gateway_method_settings" "route" {
  for_each = { for k, r in local.routes : k => r if r.throttle != null }

  rest_api_id = aws_api_gateway_rest_api.this.id
  stage_name  = aws_api_gateway_stage.this.stage_name
  method_path = "${trimprefix(each.value.path, "/")}/${each.value.method == "any" ? "*" : upper(each.value.method)}"

  settings {
    throttling_rate_limit  = each.value.throttle.rate
    throttling_burst_limit = each.value.throttle.burst
  }
}

# ---------------------------------------------------------------------------
# Permission for API Gateway to call each function's `live` alias, only on its own route.
# ---------------------------------------------------------------------------

resource "aws_lambda_permission" "this" {
  for_each = local.routes

  statement_id  = "AllowApiGateway-${local.name}"
  action        = "lambda:InvokeFunction"
  principal     = "apigateway.amazonaws.com"
  function_name = each.value.function_name
  qualifier     = each.value.alias_name

  # execution_arn/<stage>/<METHOD>/<path>, with {params} as wildcards.
  source_arn = "${aws_api_gateway_rest_api.this.execution_arn}/*/${each.value.method == "any" ? "*" : upper(each.value.method)}${replace(each.value.path, "/\\{[^}]+\\}/", "*")}"
}

# ---------------------------------------------------------------------------
# WAF: blocks abusive IPs and common attacks before they reach the API.
# Only created when waf.enabled = true (the default).
# ---------------------------------------------------------------------------

resource "aws_wafv2_web_acl" "this" {
  count = var.waf.enabled ? 1 : 0

  name  = "${local.name}-api"
  scope = "REGIONAL"

  default_action {
    allow {}
  }

  # Rule 1: block any single IP sending more than ip_rate_limit requests in 5 minutes.
  rule {
    name     = "ip-rate-limit"
    priority = 1

    action {
      block {}
    }

    statement {
      rate_based_statement {
        limit                 = var.waf.ip_rate_limit
        aggregate_key_type    = "IP"
        evaluation_window_sec = 300
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${local.name}-ip-rate-limit"
      sampled_requests_enabled   = true
    }
  }

  # Rule 2: AWS managed rules for common attacks (bad inputs, known exploits).
  dynamic "rule" {
    for_each = var.waf.common_rules ? [1] : []
    content {
      name     = "aws-common-rules"
      priority = 2

      override_action {
        none {}
      }

      statement {
        managed_rule_group_statement {
          vendor_name = "AWS"
          name        = "AWSManagedRulesCommonRuleSet"
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        metric_name                = "${local.name}-common-rules"
        sampled_requests_enabled   = true
      }
    }
  }

  # Rule 3 (optional, extra cost): AWS Bot Control.
  dynamic "rule" {
    for_each = var.waf.bot_control ? [1] : []
    content {
      name     = "aws-bot-control"
      priority = 3

      override_action {
        none {}
      }

      statement {
        managed_rule_group_statement {
          vendor_name = "AWS"
          name        = "AWSManagedRulesBotControlRuleSet"

          managed_rule_group_configs {
            aws_managed_rules_bot_control_rule_set {
              inspection_level = "COMMON"
            }
          }
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        metric_name                = "${local.name}-bot-control"
        sampled_requests_enabled   = true
      }
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${local.name}-api"
    sampled_requests_enabled   = true
  }

  tags = local.tags
}

resource "aws_wafv2_web_acl_association" "this" {
  count = var.waf.enabled ? 1 : 0

  resource_arn = aws_api_gateway_stage.this.arn
  web_acl_arn  = aws_wafv2_web_acl.this[0].arn
}

# Upgrading from v0.5 or earlier: the WAF moved to index [0] when `count` was added.
# These blocks tell OpenTofu it's the same resource, so apps that keep WAF on don't get it deleted and recreated.
moved {
  from = aws_wafv2_web_acl.this
  to   = aws_wafv2_web_acl.this[0]
}

moved {
  from = aws_wafv2_web_acl_association.this
  to   = aws_wafv2_web_acl_association.this[0]
}
