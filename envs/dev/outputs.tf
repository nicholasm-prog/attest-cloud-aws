output "site_url" {
  description = "Open this in a browser."
  value       = module.app.site_url
}

output "api_url" {
  description = "HTTP API base URL (try <api_url>health)."
  value       = module.app.api_url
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
