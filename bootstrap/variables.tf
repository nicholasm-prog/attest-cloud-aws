variable "region" {
  type        = string
  description = "AWS region for the state bucket."
  default     = "us-east-1"
}

variable "name_prefix" {
  type        = string
  description = "Prefix for resource names."
  default     = "attestcloud"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,20}$", var.name_prefix))
    error_message = "name_prefix must be 3-21 lowercase letters, digits or hyphens, starting with a letter."
  }
}

variable "owner" {
  type        = string
  description = "Handle of the person accountable for these resources (used in Owner and VantaOwner tags); not an email."

  validation {
    condition     = !strcontains(var.owner, "@")
    error_message = "owner must be a handle, not an email address."
  }
}
