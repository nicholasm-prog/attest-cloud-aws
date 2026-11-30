# vanta-integration

Creates the `vanta-auditor` IAM role that Vanta uses to scan the account.

1. In Vanta, open **Integrations → AWS → Connect**. Copy Vanta's AWS account ID and your external ID.
2. Put them in `envs/dev/terraform.tfvars` under `vanta = { aws_account_id = "...", external_id = "..." }` and apply.
3. Paste the `vanta_role_arn` output back into Vanta.

**Permissions:** the role gets AWS's `SecurityAudit` managed policy (read configuration only), plus an explicit deny on reading data: S3 objects, DynamoDB items, secrets, parameters, log events and KMS decrypt. That deny is itself evidence of least privilege for a vendor.

Vanta's required permissions change from time to time. If Vanta reports missing permissions, compare against its current setup guide and add only what it names.
