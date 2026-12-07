# Governed access to Amazon Bedrock (a managed service: no self-hosted model).
#
#   client --SigV4--> HTTP API POST /ai/ask --> gateway Lambda (private subnets)
#     --PrivateLink--> bedrock-runtime VPC endpoint --> one allow-listed, in-region model
#
# Controls: one model allowed by IAM and by the endpoint policy; in-region model IDs only;
# a Bedrock Guardrail on every call (content filters, prompt-attack filter, PII blocking);
# invocation logging to a KMS-encrypted log group; capped output tokens and concurrency.

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}
data "aws_region" "current" {}

locals {
  account_id    = data.aws_caller_identity.current.account_id
  partition     = data.aws_partition.current.partition
  region        = data.aws_region.current.region
  function_name = "${var.name_prefix}-ai-gateway"
  model_arn     = "arn:${local.partition}:bedrock:${local.region}::foundation-model/${var.model_id}"
}

# ---------------------------------------------------------------------------
# Encryption key for prompts and answers at rest (SOC 2 CC6.7, C1.1)
# ---------------------------------------------------------------------------

data "aws_iam_policy_document" "ai_key" {
  # checkov:skip=CKV_AWS_109:KMS key policy, resource "*" refers to this key only
  # checkov:skip=CKV_AWS_111:KMS key policy, resource "*" refers to this key only
  # checkov:skip=CKV_AWS_356:KMS key policy, resource "*" refers to this key only
  statement {
    sid       = "AccountAdmin"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:${local.partition}:iam::${local.account_id}:root"]
    }
  }

  statement {
    sid       = "CloudWatchLogsEncrypt"
    actions   = ["kms:Encrypt*", "kms:Decrypt*", "kms:ReEncrypt*", "kms:GenerateDataKey*", "kms:Describe*"]
    resources = ["*"]

    principals {
      type        = "Service"
      identifiers = ["logs.${local.region}.amazonaws.com"]
    }

    condition {
      test     = "ArnLike"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = ["arn:${local.partition}:logs:${local.region}:${local.account_id}:*"]
    }
  }
}

resource "aws_kms_key" "ai" {
  description             = "${var.name_prefix} AI gateway: prompts, answers and guardrail"
  enable_key_rotation     = true
  deletion_window_in_days = 30
  policy                  = data.aws_iam_policy_document.ai_key.json
}

resource "aws_kms_alias" "ai" {
  name          = "alias/${var.name_prefix}-ai"
  target_key_id = aws_kms_key.ai.key_id
}

# ---------------------------------------------------------------------------
# Model invocation logging: who called which model, with prompt and answer (SOC 2 CC7.2)
# This is an account-wide Bedrock setting.
# ---------------------------------------------------------------------------

resource "aws_cloudwatch_log_group" "invocations" {
  name              = "/aws/bedrock/${var.name_prefix}-invocations"
  retention_in_days = var.log_retention_days
  kms_key_id        = aws_kms_key.ai.arn
}

data "aws_iam_policy_document" "invocation_logging_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["bedrock.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [local.account_id]
    }

    condition {
      test     = "ArnLike"
      variable = "aws:SourceArn"
      values   = ["arn:${local.partition}:bedrock:${local.region}:${local.account_id}:*"]
    }
  }
}

resource "aws_iam_role" "invocation_logging" {
  name               = "${var.name_prefix}-bedrock-invocation-logging"
  assume_role_policy = data.aws_iam_policy_document.invocation_logging_assume.json
}

data "aws_iam_policy_document" "invocation_logging" {
  statement {
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.invocations.arn}:log-stream:*"]
  }
}

resource "aws_iam_role_policy" "invocation_logging" {
  name   = "write-invocation-logs"
  role   = aws_iam_role.invocation_logging.id
  policy = data.aws_iam_policy_document.invocation_logging.json
}

resource "aws_bedrock_model_invocation_logging_configuration" "this" {
  logging_config {
    text_data_delivery_enabled      = true
    image_data_delivery_enabled     = false
    embedding_data_delivery_enabled = false

    cloudwatch_config {
      log_group_name = aws_cloudwatch_log_group.invocations.name
      role_arn       = aws_iam_role.invocation_logging.arn
    }
  }

  depends_on = [aws_iam_role_policy.invocation_logging]
}

# ---------------------------------------------------------------------------
# Guardrail on every call: harmful content, prompt attacks, personal data (SOC 2 CC6.1, C1.1, P-series)
# ---------------------------------------------------------------------------

resource "aws_bedrock_guardrail" "this" {
  name                      = "${var.name_prefix}-guardrail"
  description               = "Applied to every AttestCloud AI gateway call"
  kms_key_arn               = aws_kms_key.ai.arn
  blocked_input_messaging   = "This request was blocked by the AttestCloud AI usage policy."
  blocked_outputs_messaging = "The answer was blocked by the AttestCloud AI usage policy."

  content_policy_config {
    dynamic "filters_config" {
      for_each = toset(["HATE", "INSULTS", "SEXUAL", "VIOLENCE", "MISCONDUCT"])
      content {
        type            = filters_config.value
        input_strength  = "HIGH"
        output_strength = "HIGH"
      }
    }

    filters_config {
      type            = "PROMPT_ATTACK"
      input_strength  = "HIGH"
      output_strength = "NONE"
    }
  }

  sensitive_information_policy_config {
    # Secrets and identifiers that must never reach the model or come back from it.
    dynamic "pii_entities_config" {
      for_each = toset([
        "AWS_ACCESS_KEY", "AWS_SECRET_KEY", "PASSWORD", "PIN",
        "US_SOCIAL_SECURITY_NUMBER", "US_PASSPORT_NUMBER", "DRIVER_ID",
        "CREDIT_DEBIT_CARD_NUMBER", "CREDIT_DEBIT_CARD_CVV", "CREDIT_DEBIT_CARD_EXPIRY",
        "US_BANK_ACCOUNT_NUMBER", "US_BANK_ROUTING_NUMBER", "INTERNATIONAL_BANK_ACCOUNT_NUMBER",
      ])
      content {
        type   = pii_entities_config.value
        action = "BLOCK"
      }
    }

    # Contact details are masked rather than blocked.
    dynamic "pii_entities_config" {
      for_each = toset(["EMAIL", "PHONE", "ADDRESS", "NAME"])
      content {
        type   = pii_entities_config.value
        action = "ANONYMIZE"
      }
    }
  }
}

resource "aws_bedrock_guardrail_version" "this" {
  guardrail_arn = aws_bedrock_guardrail.this.guardrail_arn
  description   = "Version used by the AI gateway"
}

# ---------------------------------------------------------------------------
# Private path to Bedrock: interface VPC endpoint, locked to one model (SOC 2 CC6.6)
# About $7.30/month (one AZ).
# ---------------------------------------------------------------------------

resource "aws_security_group" "lambda" {
  name        = "${local.function_name}-sg"
  description = "AI gateway Lambda: HTTPS to the Bedrock endpoint only"
  vpc_id      = var.vpc_id
}

resource "aws_security_group" "endpoint" {
  name        = "${var.name_prefix}-bedrock-endpoint-sg"
  description = "Bedrock runtime endpoint: HTTPS from the AI gateway Lambda only"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_egress_rule" "lambda_to_endpoint" {
  security_group_id            = aws_security_group.lambda.id
  description                  = "HTTPS to the Bedrock runtime endpoint"
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
  referenced_security_group_id = aws_security_group.endpoint.id
}

resource "aws_vpc_security_group_ingress_rule" "endpoint_from_lambda" {
  security_group_id            = aws_security_group.endpoint.id
  description                  = "HTTPS from the AI gateway Lambda"
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
  referenced_security_group_id = aws_security_group.lambda.id
}

data "aws_iam_policy_document" "endpoint" {
  statement {
    sid       = "OnlyThisModelFromThisAccount"
    actions   = ["bedrock:InvokeModel"]
    resources = [local.model_arn]

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:PrincipalAccount"
      values   = [local.account_id]
    }
  }

  statement {
    sid       = "OnlyThisGuardrail"
    actions   = ["bedrock:ApplyGuardrail"]
    resources = [aws_bedrock_guardrail.this.guardrail_arn]

    principals {
      type        = "AWS"
      identifiers = ["*"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:PrincipalAccount"
      values   = [local.account_id]
    }
  }
}

resource "aws_vpc_endpoint" "bedrock_runtime" {
  vpc_id              = var.vpc_id
  service_name        = "com.amazonaws.${local.region}.bedrock-runtime"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = true
  subnet_ids          = [var.private_subnet_ids[0]]
  security_group_ids  = [aws_security_group.endpoint.id]
  policy              = data.aws_iam_policy_document.endpoint.json

  tags = {
    Name = "${var.name_prefix}-bedrock-runtime-endpoint"
  }
}

# ---------------------------------------------------------------------------
# Gateway Lambda: least privilege to one model and one guardrail (SOC 2 CC6.1)
# ---------------------------------------------------------------------------

data "archive_file" "lambda" {
  type        = "zip"
  source_dir  = var.lambda_source_dir
  output_path = "${var.build_dir}/${local.function_name}.zip"
  excludes    = ["tests", "__pycache__"]
}

resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${local.function_name}"
  retention_in_days = var.log_retention_days
  kms_key_id        = aws_kms_key.ai.arn
}

data "aws_iam_policy_document" "lambda_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda" {
  name               = "${local.function_name}-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
}

resource "aws_iam_role_policy_attachment" "lambda_vpc" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:${local.partition}:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

data "aws_iam_policy_document" "lambda" {
  statement {
    sid       = "InvokeOnlyTheAllowListedModel"
    actions   = ["bedrock:InvokeModel"]
    resources = [local.model_arn]
  }

  statement {
    sid       = "ApplyOnlyThisGuardrail"
    actions   = ["bedrock:ApplyGuardrail"]
    resources = [aws_bedrock_guardrail.this.guardrail_arn]
  }

  statement {
    sid       = "AiKey"
    actions   = ["kms:Decrypt", "kms:GenerateDataKey"]
    resources = [aws_kms_key.ai.arn]
  }

  statement {
    sid       = "Logs"
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.lambda.arn}:*"]
  }

  statement {
    sid       = "Tracing"
    actions   = ["xray:PutTraceSegments", "xray:PutTelemetryRecords"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "lambda" {
  name   = "least-privilege"
  role   = aws_iam_role.lambda.id
  policy = data.aws_iam_policy_document.lambda.json
}

resource "aws_lambda_function" "gateway" {
  function_name                  = local.function_name
  description                    = "AttestCloud AI gateway to Amazon Bedrock"
  role                           = aws_iam_role.lambda.arn
  runtime                        = "python3.12"
  handler                        = "gateway.handler"
  filename                       = data.archive_file.lambda.output_path
  source_code_hash               = data.archive_file.lambda.output_base64sha256
  timeout                        = 30
  memory_size                    = 256
  reserved_concurrent_executions = 2
  kms_key_arn                    = aws_kms_key.ai.arn

  environment {
    variables = {
      MODEL_ID          = var.model_id
      GUARDRAIL_ID      = aws_bedrock_guardrail.this.guardrail_id
      GUARDRAIL_VERSION = aws_bedrock_guardrail_version.this.version
      MAX_OUTPUT_TOKENS = tostring(var.max_output_tokens)
    }
  }

  vpc_config {
    subnet_ids         = var.private_subnet_ids
    security_group_ids = [aws_security_group.lambda.id]
  }

  tracing_config {
    mode = "Active"
  }

  logging_config {
    log_format = "JSON"
    log_group  = aws_cloudwatch_log_group.lambda.name
  }

  depends_on = [aws_iam_role_policy.lambda, aws_iam_role_policy_attachment.lambda_vpc, aws_vpc_endpoint.bedrock_runtime]
}

resource "aws_cloudwatch_metric_alarm" "gateway_errors" {
  alarm_name          = "${local.function_name}-errors"
  alarm_description   = "The AI gateway Lambda returned errors."
  namespace           = "AWS/Lambda"
  metric_name         = "Errors"
  dimensions          = { FunctionName = aws_lambda_function.gateway.function_name }
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 5
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.security_alerts_topic_arn]
}

# ---------------------------------------------------------------------------
# API route: IAM (SigV4) auth required (SOC 2 CC6.1)
# ---------------------------------------------------------------------------

resource "aws_apigatewayv2_integration" "gateway" {
  api_id                 = var.api_id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.gateway.invoke_arn
  payload_format_version = "2.0"
}

resource "aws_apigatewayv2_route" "ask" {
  api_id             = var.api_id
  route_key          = "POST /ai/ask"
  target             = "integrations/${aws_apigatewayv2_integration.gateway.id}"
  authorization_type = "AWS_IAM"
}

resource "aws_lambda_permission" "api_gateway" {
  statement_id  = "AllowHttpApiInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.gateway.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${var.api_execution_arn}/*/POST/ai/ask"
}
