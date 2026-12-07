output "site_url" {
  description = "HTTPS URL of the static site."
  value       = "https://${aws_cloudfront_distribution.site.domain_name}"
}

output "api_url" {
  description = "Base URL of the HTTP API. /health is public; /items needs SigV4 (IAM) signing."
  value       = aws_apigatewayv2_stage.default.invoke_url
}

output "api_id" {
  description = "ID of the HTTP API, for modules that add their own routes (such as ai-gateway)."
  value       = aws_apigatewayv2_api.this.id
}

output "api_execution_arn" {
  description = "Execution ARN of the HTTP API, for Lambda invoke permissions on added routes."
  value       = aws_apigatewayv2_api.this.execution_arn
}

output "items_table_name" {
  description = "DynamoDB table name."
  value       = aws_dynamodb_table.items.name
}

output "app_kms_key_arn" {
  description = "KMS key encrypting app data and logs."
  value       = aws_kms_key.app.arn
}
