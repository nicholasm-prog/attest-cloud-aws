# Runs with mock providers: no AWS account, no Bedrock calls.

mock_provider "aws" {
  # Mock policy documents return random text by default; the provider needs valid JSON.
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"none:null\",\"Resource\":\"*\"}]}" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "123456789012" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }

  # Mock resources get random ARNs by default; the provider validates ARNs passed between resources.
  mock_resource "aws_kms_key" {
    defaults = { arn = "arn:aws:kms:us-east-1:123456789012:key/11111111-2222-3333-4444-555555555555" }
  }
  mock_resource "aws_cloudwatch_log_group" {
    defaults = { arn = "arn:aws:logs:us-east-1:123456789012:log-group:mock" }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::123456789012:role/mock" }
  }
  mock_resource "aws_bedrock_guardrail" {
    defaults = {
      guardrail_arn = "arn:aws:bedrock:us-east-1:123456789012:guardrail/mockguardrail"
      guardrail_id  = "mockguardrail"
    }
  }
  mock_resource "aws_bedrock_guardrail_version" {
    defaults = { version = "1" }
  }
  mock_resource "aws_lambda_function" {
    defaults = {
      arn        = "arn:aws:lambda:us-east-1:123456789012:function:mock"
      invoke_arn = "arn:aws:apigateway:us-east-1:lambda:path/2015-03-31/functions/arn:aws:lambda:us-east-1:123456789012:function:mock/invocations"
    }
  }
}

mock_provider "archive" {}

variables {
  name_prefix               = "test"
  model_id                  = "amazon.nova-micro-v1:0"
  max_output_tokens         = 512
  lambda_source_dir         = "../../app/ai_gateway"
  build_dir                 = ".build"
  vpc_id                    = "vpc-12345678"
  private_subnet_ids        = ["subnet-aaaa1111", "subnet-bbbb2222"]
  api_id                    = "mockapi"
  api_execution_arn         = "arn:aws:execute-api:us-east-1:123456789012:mockapi"
  log_retention_days        = 365
  security_alerts_topic_arn = "arn:aws:sns:us-east-1:123456789012:test-security-alerts"
}

run "lambda_can_call_only_the_allow_listed_model" {
  command = apply

  assert {
    condition = alltrue([
      for s in data.aws_iam_policy_document.lambda.statement :
      toset(s.resources) == toset(["arn:aws:bedrock:us-east-1::foundation-model/amazon.nova-micro-v1:0"])
      if contains(s.actions, "bedrock:InvokeModel")
    ])
    error_message = "The Lambda role may invoke only the one allow-listed, in-region model (CC6.1)."
  }

  assert {
    condition = length([
      for s in data.aws_iam_policy_document.lambda.statement : s
      if anytrue([for a in s.actions : startswith(a, "bedrock:") && a != "bedrock:InvokeModel" && a != "bedrock:ApplyGuardrail"])
    ]) == 0
    error_message = "The Lambda role must have no other Bedrock permissions."
  }

  assert {
    condition     = aws_lambda_function.gateway.environment[0].variables["MODEL_ID"] == "amazon.nova-micro-v1:0"
    error_message = "The gateway must call the configured model."
  }

  assert {
    condition     = aws_lambda_function.gateway.reserved_concurrent_executions == 2
    error_message = "Gateway concurrency must be capped (cost and abuse control)."
  }
}

run "traffic_stays_private_and_locked_to_the_model" {
  command = apply

  assert {
    condition     = aws_vpc_endpoint.bedrock_runtime.vpc_endpoint_type == "Interface" && aws_vpc_endpoint.bedrock_runtime.private_dns_enabled
    error_message = "Bedrock must be reached through a private interface endpoint (CC6.6)."
  }

  assert {
    condition     = aws_vpc_endpoint.bedrock_runtime.service_name == "com.amazonaws.us-east-1.bedrock-runtime"
    error_message = "The endpoint must be for bedrock-runtime in this region."
  }

  assert {
    condition = alltrue([
      for s in data.aws_iam_policy_document.endpoint.statement :
      toset(s.resources) == toset(["arn:aws:bedrock:us-east-1::foundation-model/amazon.nova-micro-v1:0"])
      if contains(s.actions, "bedrock:InvokeModel")
    ])
    error_message = "The endpoint policy must allow only the allow-listed model."
  }

  assert {
    condition     = aws_vpc_security_group_egress_rule.lambda_to_endpoint.from_port == 443 && aws_vpc_security_group_egress_rule.lambda_to_endpoint.referenced_security_group_id == aws_security_group.endpoint.id
    error_message = "The Lambda may only send HTTPS to the endpoint."
  }

  assert {
    condition     = aws_apigatewayv2_route.ask.authorization_type == "AWS_IAM"
    error_message = "POST /ai/ask must require IAM (SigV4) auth (CC6.1)."
  }
}

run "guardrail_blocks_secrets_and_prompt_attacks" {
  command = apply

  assert {
    condition = alltrue([
      for t in ["US_SOCIAL_SECURITY_NUMBER", "CREDIT_DEBIT_CARD_NUMBER", "AWS_SECRET_KEY", "PASSWORD"] :
      contains([for p in aws_bedrock_guardrail.this.sensitive_information_policy_config[0].pii_entities_config : p.type if p.action == "BLOCK"], t)
    ])
    error_message = "The guardrail must block secrets and sensitive identifiers (C1.1)."
  }

  assert {
    condition = contains(
      [for f in aws_bedrock_guardrail.this.content_policy_config[0].filters_config : f.input_strength if f.type == "PROMPT_ATTACK"],
      "HIGH"
    )
    error_message = "The prompt-attack filter must be on at HIGH."
  }

  assert {
    condition     = aws_bedrock_guardrail.this.kms_key_arn == aws_kms_key.ai.arn
    error_message = "The guardrail must be encrypted with the AI key."
  }

  assert {
    condition     = aws_lambda_function.gateway.environment[0].variables["GUARDRAIL_VERSION"] == "1"
    error_message = "The gateway must use a pinned guardrail version, not DRAFT."
  }
}

run "every_call_is_logged_encrypted" {
  command = apply

  assert {
    condition     = aws_bedrock_model_invocation_logging_configuration.this.logging_config[0].text_data_delivery_enabled
    error_message = "Bedrock invocation logging must record text prompts and answers (CC7.2)."
  }

  assert {
    condition     = aws_bedrock_model_invocation_logging_configuration.this.logging_config[0].cloudwatch_config[0].log_group_name == aws_cloudwatch_log_group.invocations.name
    error_message = "Invocation logs must go to the module's log group."
  }

  assert {
    condition     = aws_cloudwatch_log_group.invocations.kms_key_id == aws_kms_key.ai.arn && aws_cloudwatch_log_group.invocations.retention_in_days >= 365
    error_message = "Invocation logs must be KMS-encrypted and kept at least a year."
  }

  assert {
    condition     = aws_kms_key.ai.enable_key_rotation
    error_message = "The AI key must rotate."
  }
}

run "rejects_cross_region_inference_profiles" {
  command = plan

  variables {
    model_id = "us.anthropic.claude-haiku-4-5-20251001-v1:0"
  }

  expect_failures = [var.model_id]
}

run "rejects_global_inference_profiles" {
  command = plan

  variables {
    model_id = "global.anthropic.claude-haiku-4-5-20251001-v1:0"
  }

  expect_failures = [var.model_id]
}

run "rejects_unbounded_output" {
  command = plan

  variables {
    max_output_tokens = 100000
  }

  expect_failures = [var.max_output_tokens]
}
