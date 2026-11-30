# Drift scenarios

This shows the "maintains compliance" half of the story: something goes wrong, the tools catch it, and a reviewed change fixes it.

## Scenario A: non-compliant resources appear

`main.tf` here creates four deliberately bad resources:

| Resource | What Vanta / Prowler should flag |
|---|---|
| S3 bucket with its public access block off, no versioning | Bucket-level public access block, versioning |
| IAM user with `AdministratorAccess` attached directly, no MFA | IAM users, direct policy attachment, MFA |
| Log group with no retention or KMS | Log retention, log encryption |
| Security group allowing SSH from 0.0.0.0/0 | Unrestricted SSH |

1. Apply it: `terraform -chdir=compliance/drift-scenarios init`, then `terraform -chdir=compliance/drift-scenarios apply`.
2. Wait for Vanta's next scan (or trigger a resync), and run `uvx prowler aws --compliance soc2_aws`. Screenshot the failing tests.
3. Fix it: `terraform -chdir=compliance/drift-scenarios destroy`.
4. Re-scan and screenshot the passing tests. Save both sets in `compliance/evidence/`.

The default VPC is needed for the security group. If you deleted it, remove that resource from `main.tf`.

## Scenario B: someone turns off logging in the console

1. In the console, open **CloudTrail → attestcloud-trail → Stop logging**.
2. Within about 5 minutes the `attestcloud-cloudtrail-config-changes` alarm emails you. Vanta and Security Hub (CloudTrail.1) start failing.
3. The next daily **Drift check** job in GitHub Actions fails, and its plan shows `enable_logging: false → true`. To see it right away, run `terraform plan` in `envs/dev`.
4. Revert it the controlled way: in GitHub Actions, run the **terraform** workflow manually on `main`. The reviewer approves the `dev` environment, and the apply restores logging.
5. Write it up as an incident with `policies/incident-response.md`, and save it in `compliance/evidence/incidents/`.

Scenario B is the best one to record for a portfolio: it shows detection, alerting, change management and incident handling in one loop.
