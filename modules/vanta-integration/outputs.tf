output "role_arn" {
  description = "Paste this into Vanta's AWS connection page."
  value       = aws_iam_role.vanta.arn
}
