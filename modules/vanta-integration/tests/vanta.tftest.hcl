mock_provider "aws" {
  # Mock policy documents return random text by default; the provider needs valid JSON.
  mock_data "aws_iam_policy_document" {
    defaults = { json = "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Action\":\"none:null\",\"Resource\":\"*\"}]}" }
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
  mock_resource "aws_sns_topic" {
    defaults = { arn = "arn:aws:sns:us-east-1:123456789012:mock" }
  }
  mock_resource "aws_s3_bucket" {
    defaults = { arn = "arn:aws:s3:::mock-bucket", bucket_regional_domain_name = "mock-bucket.s3.us-east-1.amazonaws.com" }
  }
  mock_resource "aws_dynamodb_table" {
    defaults = { arn = "arn:aws:dynamodb:us-east-1:123456789012:table/mock" }
  }
  mock_resource "aws_lambda_function" {
    defaults = {
      arn        = "arn:aws:lambda:us-east-1:123456789012:function:mock"
      invoke_arn = "arn:aws:apigateway:us-east-1:lambda:path/2015-03-31/functions/arn:aws:lambda:us-east-1:123456789012:function:mock/invocations"
    }
  }
  mock_resource "aws_apigatewayv2_api" {
    defaults = { execution_arn = "arn:aws:execute-api:us-east-1:123456789012:mockapi" }
  }
  mock_resource "aws_cloudfront_distribution" {
    defaults = { arn = "arn:aws:cloudfront::123456789012:distribution/MOCK", domain_name = "mock.cloudfront.net" }
  }
  mock_resource "aws_iam_openid_connect_provider" {
    defaults = { arn = "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
}

variables {
  vanta_aws_account_id = "111122223333"
  vanta_external_id    = "example-external-id"
}

run "trust_requires_external_id" {
  command = apply

  assert {
    condition = flatten([
      for c in data.aws_iam_policy_document.vanta_assume.statement[0].condition : c.values
      if c.variable == "sts:ExternalId"
    ]) == ["example-external-id"]
    error_message = "The Vanta role must require the external ID (confused-deputy protection)."
  }
}

run "auditor_cannot_read_data" {
  command = apply

  assert {
    condition = alltrue([
      for a in ["s3:GetObject", "dynamodb:Scan", "kms:Decrypt", "secretsmanager:GetSecretValue"] :
      contains(data.aws_iam_policy_document.deny_data_access.statement[0].actions, a)
    ])
    error_message = "The Vanta role must be denied reading customer data (CC9.2)."
  }

  assert {
    condition     = endswith(aws_iam_role_policy_attachment.security_audit.policy_arn, ":policy/SecurityAudit")
    error_message = "The Vanta role must use SecurityAudit (read-only configuration)."
  }
}

run "rejects_bad_account_id" {
  command = plan

  variables {
    vanta_aws_account_id = "12345"
  }

  expect_failures = [var.vanta_aws_account_id]
}
