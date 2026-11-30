# network

A VPC with two private subnets and no route to the internet.

- **No internet gateway or NAT Gateway.** Lambda reaches DynamoDB and S3 through free gateway endpoints.
- **Default security group locked down** with no rules (CIS 5.4).
- **VPC Flow Logs** for all traffic go to a KMS-encrypted CloudWatch log group (SOC 2 CC7.2).

The Lambda in `secure-serverless-app` runs in these subnets, with egress allowed only to DynamoDB's prefix list on port 443.
