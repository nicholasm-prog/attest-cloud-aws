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

mock_provider "archive" {}

variables {
  name_prefix               = "test"
  lambda_source_dir         = "../../app/lambda"
  site_source_dir           = "../../app/site"
  build_dir                 = ".build"
  vpc_id                    = "vpc-12345678"
  private_subnet_ids        = ["subnet-aaaa1111", "subnet-bbbb2222"]
  dynamodb_prefix_list_id   = "pl-02cd2c6b"
  log_retention_days        = 365
  security_alerts_topic_arn = "arn:aws:sns:us-east-1:123456789012:test-security-alerts"
}

run "data_is_encrypted_and_backed_up" {
  command = apply

  assert {
    condition     = aws_dynamodb_table.items.server_side_encryption[0].enabled && aws_dynamodb_table.items.server_side_encryption[0].kms_key_arn == aws_kms_key.app.arn
    error_message = "DynamoDB must use the app's customer-managed KMS key (CC6.7)."
  }

  assert {
    condition     = aws_dynamodb_table.items.point_in_time_recovery[0].enabled && aws_dynamodb_table.items.deletion_protection_enabled
    error_message = "DynamoDB must have point-in-time recovery and deletion protection (A1.2)."
  }
}

run "data_routes_require_iam_auth" {
  command = apply

  assert {
    condition     = alltrue([for r in aws_apigatewayv2_route.items : r.authorization_type == "AWS_IAM"])
    error_message = "/items routes must require IAM (SigV4) auth (CC6.1)."
  }

  assert {
    condition     = aws_apigatewayv2_stage.default.default_route_settings[0].throttling_rate_limit <= 5
    error_message = "The API must be throttled."
  }
}

run "lambda_is_private_and_limited" {
  command = apply

  assert {
    condition     = toset(aws_lambda_function.api.vpc_config[0].subnet_ids) == toset(var.private_subnet_ids)
    error_message = "The Lambda must run in the private subnets (CC6.6)."
  }

  assert {
    condition     = aws_lambda_function.api.reserved_concurrent_executions == 5
    error_message = "Lambda concurrency must be capped."
  }

  assert {
    condition = alltrue([
      for e in aws_security_group.lambda.egress :
      e.from_port == 443 && e.to_port == 443 && try(length(e.cidr_blocks), 0) == 0
    ])
    error_message = "Lambda egress must be HTTPS to the DynamoDB prefix list only."
  }
}

run "site_is_private_behind_https" {
  command = apply

  assert {
    condition = alltrue([
      aws_s3_bucket_public_access_block.site.block_public_acls,
      aws_s3_bucket_public_access_block.site.block_public_policy,
      aws_s3_bucket_public_access_block.site.ignore_public_acls,
      aws_s3_bucket_public_access_block.site.restrict_public_buckets,
    ])
    error_message = "The site bucket must block all public access."
  }

  assert {
    condition     = aws_cloudfront_distribution.site.default_cache_behavior[0].viewer_protocol_policy == "redirect-to-https"
    error_message = "CloudFront must redirect HTTP to HTTPS (CC6.7)."
  }
}
