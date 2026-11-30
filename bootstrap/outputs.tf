output "state_bucket_name" {
  description = "Put this in envs/dev/backend.hcl as `bucket`."
  value       = aws_s3_bucket.state.bucket
}

output "state_bucket_arn" {
  description = "ARN of the state bucket."
  value       = aws_s3_bucket.state.arn
}

output "state_kms_key_arn" {
  description = "Put this in envs/dev/backend.hcl as `kms_key_id` and in terraform.tfvars as `state_kms_key_arn`."
  value       = aws_kms_key.state.arn
}
