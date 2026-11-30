# Backup and Recovery Policy

**Owner:** Project owner · **Review:** every 12 months · **SOC 2:** A1.2, A1.3

## What is backed up
| Data | Method | Retention |
|---|---|---|
| DynamoDB `attestcloud-items` | Point-in-time recovery (continuous) | 35 days |
| S3 site and audit log buckets | Object versioning | Old versions: 30 days (site), 90 days (logs) |
| Terraform state | S3 versioning in the state bucket | Old versions: 90 days |
| Infrastructure definition | This Git repository | Permanent |

**Targets:** recovery point objective (RPO) 5 minutes for DynamoDB; recovery time objective (RTO) 4 hours for the full environment, rebuilt from Terraform.

## Restore drill (every 6 months)
1. Restore the table to a new one from 1 hour ago:
   `aws dynamodb restore-table-to-point-in-time --source-table-name attestcloud-items --target-table-name attestcloud-items-restore-test --use-latest-restorable-time`
2. Check that the item count looks right: `aws dynamodb scan --table-name attestcloud-items-restore-test --select COUNT`
3. Delete the test table.
4. Save the commands, output and time taken in `compliance/evidence/restore-drills/YYYY-MM-DD.md`.
