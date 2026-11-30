# Runs with a mock AWS provider: no credentials, no real resources.
#   terraform init -backend=false && terraform test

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
  mock_data "aws_caller_identity" {
    defaults = { account_id = "123456789012" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
  mock_data "aws_region" {
    defaults = { region = "us-east-1" }
  }
}

variables {
  name_prefix        = "test"
  alert_email        = "alerts@example.com"
  monthly_budget_usd = 10
  log_retention_days = 365
}

run "cloudtrail_is_global_tamper_evident_and_encrypted" {
  command = apply

  assert {
    condition     = aws_cloudtrail.main.is_multi_region_trail && aws_cloudtrail.main.include_global_service_events
    error_message = "CloudTrail must cover all regions and global services (CC7.2)."
  }

  assert {
    condition     = aws_cloudtrail.main.enable_log_file_validation && aws_cloudtrail.main.enable_logging
    error_message = "CloudTrail must be logging with log file validation on."
  }

  assert {
    condition     = aws_cloudtrail.main.kms_key_id == aws_kms_key.logs.arn
    error_message = "CloudTrail logs must be encrypted with the module's KMS key (CC6.7)."
  }

  assert {
    condition     = aws_kms_key.logs.enable_key_rotation
    error_message = "The log KMS key must rotate."
  }
}

run "log_storage_is_private_and_retained" {
  command = apply

  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.audit_logs.block_public_acls,
      aws_s3_bucket_public_access_block.audit_logs.block_public_policy,
      aws_s3_bucket_public_access_block.audit_logs.ignore_public_acls,
      aws_s3_bucket_public_access_block.audit_logs.restrict_public_buckets,
    ])
    error_message = "The audit log bucket must block all public access."
  }

  assert {
    condition     = aws_s3_bucket_versioning.audit_logs.versioning_configuration[0].status == "Enabled"
    error_message = "The audit log bucket must be versioned."
  }

  assert {
    condition     = aws_cloudwatch_log_group.cloudtrail.retention_in_days >= 365
    error_message = "CloudTrail logs must be kept at least a year."
  }

  assert {
    condition     = aws_s3_bucket.audit_logs.bucket == "test-audit-logs-123456789012"
    error_message = "Unexpected audit bucket name."
  }
}

run "account_guardrails_and_monitoring_are_on" {
  command = apply

  assert {
    condition     = aws_iam_account_password_policy.this.minimum_password_length >= 14
    error_message = "Passwords must be at least 14 characters (CC6.1)."
  }

  assert {
    condition     = aws_s3_account_public_access_block.this.block_public_policy && aws_s3_account_public_access_block.this.restrict_public_buckets
    error_message = "The account-level S3 public access block must be on."
  }

  assert {
    condition     = aws_ebs_encryption_by_default.this.enabled
    error_message = "EBS encryption by default must be on."
  }

  assert {
    condition     = aws_guardduty_detector.this.enable && aws_config_configuration_recorder_status.this.is_enabled
    error_message = "GuardDuty and AWS Config must be enabled (CC7.1)."
  }

  assert {
    condition     = length(aws_cloudwatch_metric_alarm.security) == 5
    error_message = "All five CloudTrail security alarms must exist (CC7.3)."
  }
}

run "rejects_short_log_retention" {
  command = plan

  variables {
    log_retention_days = 30
  }

  expect_failures = [var.log_retention_days]
}

run "rejects_invalid_email" {
  command = plan

  variables {
    alert_email = "not-an-email"
  }

  expect_failures = [var.alert_email]
}
