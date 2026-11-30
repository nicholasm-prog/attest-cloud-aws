# security-baseline

Account-wide controls that every SOC 2 audit of AWS checks first.

| Resource | Control | SOC 2 |
|---|---|---|
| IAM password policy (14 chars, 90-day max age, 24 reuse) | Strong authentication | CC6.1 |
| Account S3 public access block, default EBS encryption | No public data, encryption at rest | CC6.6, CC6.7 |
| IAM Access Analyzer | Finds resources shared outside the account | CC6.1, CC6.6 |
| KMS key with rotation, audit log bucket (versioned, TLS-only, lifecycle) | Protected, retained logs | CC6.7, CC7.2 |
| CloudTrail: all regions, log file validation, KMS, CloudWatch Logs | Tamper-evident audit trail | CC7.2 |
| 5 metric filters + alarms → encrypted SNS → email | Alerting on risky activity | CC7.2, CC7.3 |
| AWS Config recorder, GuardDuty, Security Hub (FSBP standard) | Continuous monitoring and threat detection | CC7.1, CC7.2 |
| Monthly budget with email alerts | Cost guardrail | — |

## Inputs

| Name | Type | Description |
|---|---|---|
| `name_prefix` | string | Prefix for resource names |
| `alert_email` | string | Receives alarms and budget alerts |
| `monthly_budget_usd` | number | Budget limit in USD |
| `log_retention_days` | number | 365 or more, from CloudWatch's allowed values |

## Notes

- Confirm the SNS subscription email after the first apply, or alarms go nowhere.
- GuardDuty and Security Hub are free for 30 days, then charge per event or check. On a small account this is usually a few dollars a month.
- For stricter log immutability, enable S3 Object Lock on the audit bucket. It's left off so `terraform destroy` works in a learning account.
