variable "name_prefix" {
  type        = string
  description = "Prefix for resource names."

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,20}$", var.name_prefix))
    error_message = "name_prefix must be 3-21 lowercase letters, digits or hyphens, starting with a letter."
  }
}

variable "alert_email" {
  type        = string
  description = "Email that receives security alarms and budget alerts (confirm the SNS subscription email after apply)."
  sensitive   = true

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", var.alert_email))
    error_message = "alert_email must be an email address."
  }
}

variable "monthly_budget_usd" {
  type        = number
  description = "Monthly cost budget in USD; alerts at 80% actual and 100% forecast."

  validation {
    condition     = var.monthly_budget_usd > 0 && var.monthly_budget_usd <= 1000
    error_message = "monthly_budget_usd must be between 0 and 1000."
  }
}

variable "log_retention_days" {
  type        = number
  description = "Days to keep audit logs in S3 and CloudWatch (SOC 2 auditors usually expect at least 365)."

  validation {
    condition     = contains([365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.log_retention_days)
    error_message = "log_retention_days must be a CloudWatch-supported value of at least 365 (365, 400, 545, 731, 1096, 1827, ...)."
  }
}
