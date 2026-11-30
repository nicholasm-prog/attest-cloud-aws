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
  name_prefix              = "test"
  github_repository        = "octo/attestcloud"
  github_apply_environment = "dev"
  state_bucket_arn         = "arn:aws:s3:::test-tfstate"
  state_kms_key_arn        = "arn:aws:kms:us-east-1:123456789012:key/test"
}

run "apply_role_only_from_protected_environment" {
  command = apply

  assert {
    condition = flatten([
      for c in data.aws_iam_policy_document.apply_assume.statement[0].condition : c.values
      if c.variable == "token.actions.githubusercontent.com:sub"
    ]) == ["repo:octo/attestcloud:environment:dev"]
    error_message = "Only the protected dev environment may assume the apply role (CC8.1)."
  }
}

run "plan_role_is_read_only_and_scoped_to_repo" {
  command = apply

  assert {
    condition = alltrue([
      for v in flatten([
        for c in data.aws_iam_policy_document.plan_assume.statement[0].condition : c.values
        if c.variable == "token.actions.githubusercontent.com:sub"
      ]) : startswith(v, "repo:octo/attestcloud:") && !strcontains(v, "*")
    ])
    error_message = "The plan role must trust only this repository, with no wildcards."
  }

  assert {
    condition     = endswith(aws_iam_role_policy_attachment.plan_read_only.policy_arn, ":policy/ReadOnlyAccess")
    error_message = "The plan role must be read-only."
  }
}

run "rejects_malformed_repository" {
  command = plan

  variables {
    github_repository = "attestcloud"
  }

  expect_failures = [var.github_repository]
}
