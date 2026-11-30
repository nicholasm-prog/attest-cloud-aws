output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.this.id
}

output "private_subnet_ids" {
  description = "IDs of the private subnets."
  value       = aws_subnet.private[*].id
}

output "dynamodb_prefix_list_id" {
  description = "Prefix list for the DynamoDB gateway endpoint, for tight security group egress rules."
  value       = aws_vpc_endpoint.gateway["dynamodb"].prefix_list_id
}
