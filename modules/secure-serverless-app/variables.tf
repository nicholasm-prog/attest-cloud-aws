variable "name_prefix" {
  type        = string
  description = "Prefix for resource names."

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,20}$", var.name_prefix))
    error_message = "name_prefix must be 3-21 lowercase letters, digits or hyphens, starting with a letter."
  }
}

variable "lambda_source_dir" {
  type        = string
  description = "Directory holding the Lambda's Python code (handler.py)."
}

variable "site_source_dir" {
  type        = string
  description = "Directory holding the static site (index.html)."
}

variable "build_dir" {
  type        = string
  description = "Git-ignored directory where the Lambda zip is written."
}

variable "vpc_id" {
  type        = string
  description = "VPC the Lambda runs in (network output vpc_id)."
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "Private subnets for the Lambda (network output private_subnet_ids)."

  validation {
    condition     = length(var.private_subnet_ids) >= 2
    error_message = "Give at least two subnets so the Lambda spans two Availability Zones."
  }
}

variable "dynamodb_prefix_list_id" {
  type        = string
  description = "Prefix list of the DynamoDB gateway endpoint (network output dynamodb_prefix_list_id)."
}

variable "log_retention_days" {
  type        = number
  description = "Days to keep Lambda and API access logs."

  validation {
    condition     = var.log_retention_days >= 365
    error_message = "log_retention_days must be at least 365."
  }
}

variable "security_alerts_topic_arn" {
  type        = string
  description = "SNS topic for the app's error alarms (security-baseline output security_alerts_topic_arn)."
}
