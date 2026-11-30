variable "name_prefix" {
  type        = string
  description = "Prefix for resource names."

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,20}$", var.name_prefix))
    error_message = "name_prefix must be 3-21 lowercase letters, digits or hyphens, starting with a letter."
  }
}

variable "github_repository" {
  type        = string
  description = "GitHub repository allowed to assume the CI roles, as owner/name."

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repository))
    error_message = "github_repository must look like owner/name."
  }
}

variable "github_apply_environment" {
  type        = string
  description = "GitHub environment (with required reviewers) whose jobs may assume the apply role."

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]+$", var.github_apply_environment))
    error_message = "github_apply_environment must be letters, digits, hyphens or underscores."
  }
}

variable "state_bucket_arn" {
  type        = string
  description = "ARN of the Terraform state bucket (bootstrap output state_bucket_arn)."

  validation {
    condition     = startswith(var.state_bucket_arn, "arn:")
    error_message = "state_bucket_arn must be an ARN."
  }
}

variable "state_kms_key_arn" {
  type        = string
  description = "ARN of the KMS key that encrypts Terraform state (bootstrap output state_kms_key_arn)."

  validation {
    condition     = startswith(var.state_kms_key_arn, "arn:")
    error_message = "state_kms_key_arn must be an ARN."
  }
}
