variable "vanta_aws_account_id" {
  type        = string
  description = "Vanta's AWS account ID, shown on Vanta's AWS connection page."

  validation {
    condition     = can(regex("^[0-9]{12}$", var.vanta_aws_account_id))
    error_message = "vanta_aws_account_id must be a 12-digit AWS account ID."
  }
}

variable "vanta_external_id" {
  type        = string
  description = "External ID that Vanta generates for your organization, shown on Vanta's AWS connection page."
  sensitive   = true

  validation {
    condition     = length(var.vanta_external_id) >= 8
    error_message = "vanta_external_id looks too short; copy it from Vanta's AWS connection page."
  }
}
