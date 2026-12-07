variable "name_prefix" {
  type        = string
  description = "Prefix for resource names."

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,20}$", var.name_prefix))
    error_message = "name_prefix must be 3-21 lowercase letters, digits or hyphens, starting with a letter."
  }
}

variable "model_id" {
  type        = string
  description = "The one Bedrock foundation model the gateway may call, as an in-region model ID (for example amazon.nova-micro-v1:0)."

  validation {
    condition     = can(regex("^[a-z0-9-]+\\.[A-Za-z0-9.:_-]+$", var.model_id))
    error_message = "model_id must be a Bedrock foundation model ID such as amazon.nova-micro-v1:0."
  }

  # Data residency: cross-region inference profiles (us., eu., apac., global. ...) route requests to
  # other regions. Only in-region foundation models are allowed.
  validation {
    condition     = !can(regex("^(us|us-gov|eu|apac|jp|au|ca|global)\\.", var.model_id))
    error_message = "Cross-region inference profiles are not allowed: requests must stay in this region. Use an in-region foundation model ID."
  }
}

variable "max_output_tokens" {
  type        = number
  description = "Upper limit on tokens the model may return per request (cost and abuse control)."

  validation {
    condition     = var.max_output_tokens >= 64 && var.max_output_tokens <= 2048
    error_message = "max_output_tokens must be between 64 and 2048."
  }
}

variable "lambda_source_dir" {
  type        = string
  description = "Directory holding the gateway's Python code (gateway.py)."
}

variable "build_dir" {
  type        = string
  description = "Git-ignored directory where the Lambda zip is written."
}

variable "vpc_id" {
  type        = string
  description = "VPC the gateway Lambda and the Bedrock endpoint live in (network output vpc_id)."
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "Private subnets for the Lambda (network output private_subnet_ids). The Bedrock endpoint uses the first one."

  validation {
    condition     = length(var.private_subnet_ids) >= 2
    error_message = "Give at least two subnets so the Lambda spans two Availability Zones."
  }
}

variable "api_id" {
  type        = string
  description = "ID of the HTTP API to add the POST /ai/ask route to (secure-serverless-app output api_id)."
}

variable "api_execution_arn" {
  type        = string
  description = "Execution ARN of that HTTP API (secure-serverless-app output api_execution_arn)."

  validation {
    condition     = startswith(var.api_execution_arn, "arn:")
    error_message = "api_execution_arn must be an ARN."
  }
}

variable "log_retention_days" {
  type        = number
  description = "Days to keep invocation and Lambda logs."

  validation {
    condition     = var.log_retention_days >= 365
    error_message = "log_retention_days must be at least 365."
  }
}

variable "security_alerts_topic_arn" {
  type        = string
  description = "SNS topic for the gateway's alarms (security-baseline output security_alerts_topic_arn)."
}
