# secure-serverless-app

The workload being audited: a static site and a small API.

```
Browser ──HTTPS──▶ CloudFront ──OAC──▶ S3 (private)          site
Browser ──HTTPS──▶ API Gateway (HTTP) ──▶ Lambda (private subnets) ──▶ DynamoDB (KMS, PITR)
```

| Control | How | SOC 2 |
|---|---|---|
| Encryption at rest | Customer-managed KMS key for DynamoDB, Lambda environment variables and log groups | CC6.7 |
| Encryption in transit | CloudFront redirects to HTTPS; buckets deny non-TLS requests | CC6.7 |
| Least privilege | The Lambda role can only Scan and PutItem on one table | CC6.1 |
| Authentication | `/items` routes need IAM (SigV4) signing; only `/health` is public | CC6.1 |
| Network isolation | Lambda in private subnets; egress only to DynamoDB on port 443 | CC6.6 |
| No public buckets | S3 site bucket is private, readable only by this CloudFront distribution | CC6.6 |
| Abuse limits | API throttled (5 requests/s, burst 10); Lambda concurrency capped at 5 | A1.1 |
| Backups | DynamoDB point-in-time recovery (35 days); S3 versioning | A1.2 |
| Monitoring | API access logs, Lambda JSON logs, X-Ray tracing, error alarm to SNS | CC7.2 |
| Security headers | CloudFront managed security-headers policy (HSTS, X-Frame-Options and others) | CC6.6 |

**Teardown:** the DynamoDB table has deletion protection. Before `terraform destroy`, turn it off:

```
aws dynamodb update-table --table-name attestcloud-items --no-deletion-protection-enabled
```

Known gaps (no WAF, no CloudFront access logs, default certificate) are listed in `compliance/control-matrix.md`.
