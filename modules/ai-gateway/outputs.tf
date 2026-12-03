output "model_id" {
  description = "The only model the gateway may call."
  value       = var.model_id
}

output "guardrail_id" {
  description = "ID of the guardrail applied to every call."
  value       = aws_bedrock_guardrail.this.guardrail_id
}

output "guardrail_version" {
  description = "Guardrail version the gateway uses."
  value       = aws_bedrock_guardrail_version.this.version
}

output "invocation_log_group" {
  description = "KMS-encrypted log group holding Bedrock invocation logs (prompts and answers)."
  value       = aws_cloudwatch_log_group.invocations.name
}

output "function_name" {
  description = "Name of the gateway Lambda."
  value       = aws_lambda_function.gateway.function_name
}
