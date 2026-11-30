output "logs_kms_key_arn" {
  description = "KMS key for audit logs; other modules use it to encrypt their CloudWatch log groups."
  value       = aws_kms_key.logs.arn
}

output "audit_log_bucket_name" {
  description = "S3 bucket holding CloudTrail and Config logs."
  value       = aws_s3_bucket.audit_logs.bucket
}

output "cloudtrail_arn" {
  description = "ARN of the multi-region CloudTrail trail."
  value       = aws_cloudtrail.main.arn
}

output "security_alerts_topic_arn" {
  description = "SNS topic for security alarms; other modules can send their alarms here."
  value       = aws_sns_topic.security_alerts.arn
}

output "guardduty_detector_id" {
  description = "GuardDuty detector ID."
  value       = aws_guardduty_detector.this.id
}
