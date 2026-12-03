variable "region" {
  type        = string
  description = "AWS region for this environment."
  default     = "us-east-1"
}

variable "owner" {
  type        = string
  description = "Handle of the person accountable for these resources (Owner and VantaOwner tags). Tags appear in plan output, which is public for this repository, so use a handle, not an email."

  validation {
    condition     = !strcontains(var.owner, "@")
    error_message = "owner must be a handle, not an email address: tags appear in public plan output."
  }
}

variable "alert_email" {
  type        = string
  description = "Email for security alarms and budget alerts."
  sensitive   = true
}

variable "monthly_budget_usd" {
  type        = number
  description = "Monthly cost budget in USD. Expected spend is roughly $15-20/month once trials end (KMS keys, the Bedrock VPC endpoint, GuardDuty, Security Hub, Config)."
  default     = 25
}

variable "github_repository" {
  type        = string
  description = "GitHub repository that runs CI, as owner/name."
}

variable "state_bucket_name" {
  type        = string
  description = "Terraform state bucket (bootstrap output state_bucket_name)."
}

variable "state_kms_key_arn" {
  type        = string
  description = "KMS key encrypting Terraform state (bootstrap output state_kms_key_arn)."
}

variable "vanta" {
  type = object({
    aws_account_id = string
    external_id    = string
  })
  description = "Vanta connection details from Vanta's AWS integration page; leave null until you have a Vanta account."
  default     = null
  # Not marked sensitive here because it decides `count`; the module marks external_id sensitive.
}
