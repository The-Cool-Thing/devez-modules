output "api_url" {
  description = "Base URL. Append a route path, e.g. <api_url>/hello."
  value       = aws_api_gateway_stage.this.invoke_url
}

output "rest_api_id" {
  description = "API Gateway ID."
  value       = aws_api_gateway_rest_api.this.id
}

output "stage_name" {
  description = "Stage name (same as env)."
  value       = aws_api_gateway_stage.this.stage_name
}

output "waf_acl_arn" {
  description = "WAF web ACL ARN. null when waf.enabled = false."
  value       = one(aws_wafv2_web_acl.this[*].arn)
}

output "waf_acl_name" {
  description = "WAF web ACL name, for finding it in the console. null when waf.enabled = false."
  value       = one(aws_wafv2_web_acl.this[*].name)
}
