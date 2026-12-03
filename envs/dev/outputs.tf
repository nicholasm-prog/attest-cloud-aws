output "site_url" {
  description = "Open this in a browser."
  value       = module.app.site_url
}

output "api_url" {
  description = "HTTP API base URL (try <api_url>health)."
  value       = module.app.api_url
}

output "ai_ask_url" {
  description = "POST {\"prompt\": \"...\"} here with SigV4 (IAM) signing to reach Bedrock through the AI gateway."
  value       = "${module.app.api_url}ai/ask"
}

output "ai_invocation_log_group" {
  description = "KMS-encrypted log group with Bedrock invocation logs (prompts and answers)."
  value       = module.ai_gateway.invocation_log_group
}

output "github_plan_role_arn" {
  description = "GitHub repository variable AWS_PLAN_ROLE_ARN."
  value       = module.iam_identity.plan_role_arn
}

output "github_apply_role_arn" {
  description = "GitHub repository variable AWS_APPLY_ROLE_ARN."
  value       = module.iam_identity.apply_role_arn
}

output "audit_log_bucket" {
  description = "Where CloudTrail and Config logs land."
  value       = module.security_baseline.audit_log_bucket_name
}

output "vanta_role_arn" {
  description = "Paste into Vanta's AWS connection page (null until `vanta` is set)."
  value       = try(module.vanta[0].role_arn, null)
}
