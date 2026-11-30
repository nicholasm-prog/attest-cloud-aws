# Status

The AttestCloud project from [SPEC.md](SPEC.md) is scaffolded to the layout in [TECH_STACK.md](TECH_STACK.md) and pushed to `main` on GitHub.
- **Ready:** every control in the control matrix has Terraform behind it, and every module has tests. All the offline checks pass.
- **Not done yet:** none of it has been applied to a real AWS account, and the GitHub repository settings the pipeline depends on aren't configured. See "Not done yet" below.

## What's built

### `bootstrap/`
Run once from a laptop. Creates the Terraform state bucket:
- KMS-encrypted, versioned, TLS-only, with all public access blocked.
- S3 native state locking (`use_lockfile = true`), so no DynamoDB table.

Its own state stays local and is git-ignored.

### `modules/`
Five modules. Each has `main.tf`, `variables.tf`, `outputs.tf`, `versions.tf`, a `README.md` and `tests/*.tftest.hcl`. Every variable has a type and a description, and most have a validation. Security settings are not inputs.

- **`security-baseline`**
  - Account guardrails: IAM password policy (14 characters, 90 days, 24 reuse), account-wide S3 public access block, EBS encryption by default, IAM Access Analyzer.
  - Logging: a KMS key with rotation, and a versioned, TLS-only audit log bucket with a 365-day lifecycle. CloudTrail covers all regions, with log file validation and KMS encryption, and also sends to CloudWatch Logs.
  - Alerting: five CloudTrail metric alarms sent to an encrypted SNS topic, then to email. They cover root use, console login without MFA, IAM policy changes, CloudTrail changes, and KMS keys being disabled or deleted.
  - Monitoring: AWS Config recording all resources, GuardDuty, and Security Hub with the AWS Foundational Security Best Practices standard.
  - Cost: a monthly budget with email alerts at 80% actual and 100% forecast.
- **`iam-identity`**
  - A GitHub OIDC identity provider, so CI needs no stored access keys.
  - A plan role with `ReadOnlyAccess` and state-bucket access, which only this repository's pull request runs and `main`-branch runs can assume.
  - An apply role with `AdministratorAccess`, which only jobs in the protected `dev` GitHub environment can assume.
- **`network`**
  - A VPC with two private subnets in two Availability Zones, and no internet gateway or NAT Gateway.
  - Free gateway endpoints for S3 and DynamoDB.
  - The default security group stripped of all rules.
  - VPC Flow Logs to a KMS-encrypted log group.
- **`secure-serverless-app`**: the workload being audited.
  - Data: a customer-managed KMS key, and a DynamoDB table with KMS encryption, point-in-time recovery and deletion protection.
  - Compute: a Python 3.12 Lambda in the private subnets. Its role is limited to `Scan` and `PutItem` on that one table, its security group allows only HTTPS to DynamoDB, it's capped at 5 concurrent runs, and it has X-Ray tracing, JSON logs and an error alarm.
  - API: an HTTP API throttled to 5 requests a second (burst 10), with access logs. `GET /health` is public; `GET /items` and `POST /items` require IAM (SigV4) signing.
  - Site: a static page from a private S3 bucket behind CloudFront, using Origin Access Control, redirect to HTTPS and the managed security-headers policy. Terraform writes `config.js` with the API URL.
- **`vanta-integration`**: the `vanta-auditor` role.
  - Vanta's account can assume it only with your external ID.
  - It has `SecurityAudit`, plus an explicit deny on reading data: S3 objects, DynamoDB items, secrets, parameters, log events and KMS decrypt.

### `envs/dev/`
Composes the modules and sets the S3 backend (bucket and key come from a git-ignored `backend.hcl`).
- Every resource gets these tags: `Project`, `Environment`, `Owner`, `ManagedBy`, `Repository`, `VantaOwner`, `VantaDescription`, `VantaContainsUserData` and `VantaNonProd`.
- The Vanta module is created only when `vanta` is set in `terraform.tfvars`.
- The provider lock file is committed.

### `app/`
- `app/lambda/handler.py`: routes `GET /health`, `GET /items` (up to 50 items) and `POST /items` (`name`, 1–100 characters), with unit tests in `app/lambda/tests/`.
- `app/site/index.html`: in AttestCloud's brand. It shows the API's health and lists how the page is protected.

### `.github/workflows/terraform.yml`
Four jobs. The table below shows each trigger. The repository variables and secrets it needs are listed at the top of the file.

### `compliance/`
- `control-matrix.md`: maps 30 controls to SOC 2 criteria CC1–CC9 and A1, each with its evidence source, plus six known gaps.
- `policies/`: four policies (access control, change management, incident response, backup and recovery).
- `evidence/`: the layout for saved evidence.
- `drift-scenarios/`:
  - Scenario A: four deliberately non-compliant resources.
  - Scenario B: turning CloudTrail off in the console.
  
  Checkov skips this folder, and nothing in `envs/` references it.

### Checks and branding
- `.checkov.yaml`: turns off 13 checks account-wide, each with a comment giving the reason. Another 11 are skipped at the specific resource, with the reason next to it. Checkov's "skipped" count includes only those 11.
- `brand/`: logos and `brand.md`.

## Verified

Checked locally on 2026-11-30 with Terraform 1.17.2, AWS provider 6.74.0, uv 0.13.10 and Python 3.12.16:

| Check | Result |
|---|---|
| `terraform fmt -check -recursive` | Clean |
| `terraform validate` (5 modules, `envs/dev`, `bootstrap`, `drift-scenarios`) | All 8 valid |
| `terraform test` (mock providers, no AWS account) | 18 of 18 pass: security-baseline 5, secure-serverless-app 4, iam-identity 3, network 3, vanta-integration 3 |
| `uv run --group dev pytest` | 8 of 8 pass |
| `uv run --group dev checkov --config-file .checkov.yaml` | 330 passed, 0 failed, 11 skipped |

The mock-provider tests prove the configuration says the right thing, such as encryption on, IAM auth on `/items`, and the apply role trusting only the `dev` environment. They can't catch problems only AWS would raise, such as a key policy AWS rejects or an IAM permission that's missing at apply time.

## Running it

**Offline checks** (no AWS account needed):
```powershell
terraform fmt -check -recursive
terraform -chdir=modules/security-baseline init -backend=false; terraform -chdir=modules/security-baseline test
uv run --group dev pytest
uv run --group dev checkov --config-file .checkov.yaml
```
Repeat the `init` and `test` lines for each module.

On Windows, a very long folder path can push files in the Python environment past the 260-character limit, and they get silently skipped. Signs of it: `ModuleNotFoundError` from inside `botocore`, or Terraform's "Filename too long" warnings. Either keep the repo in a short path, or set `UV_PROJECT_ENVIRONMENT` to a short folder.

**Deploying** follows the README:
1. Prerequisites in the AWS console: root MFA, IAM Identity Center, then `aws sso login`.
2. Run `bootstrap/`.
3. Fill in `envs/dev/backend.hcl` and `terraform.tfvars` from the examples, then `terraform -chdir=envs/dev init -backend-config=backend.hcl` and `terraform -chdir=envs/dev apply`.
4. Confirm the SNS subscription email.

**After the first apply,** changes go through pull requests. CI posts the plan on the PR, and merging to `main` triggers an apply that waits for approval in the `dev` environment.

**Teardown:** turn off the DynamoDB table's deletion protection, then `terraform destroy`. Empty the versioned buckets before destroying `bootstrap/`.

## Interfaces

### `envs/dev` inputs and outputs

| Input | Required | Description |
|---|---|---|
| `owner` | yes | Accountable person (`Owner`, `VantaOwner` tags) |
| `alert_email` | yes | Receives alarms and budget alerts |
| `github_repository` | yes | `owner/name` allowed to assume the CI roles |
| `state_bucket_name` | yes | From `bootstrap` output |
| `state_kms_key_arn` | yes | From `bootstrap` output |
| `monthly_budget_usd` | no (10) | Budget limit |
| `region` | no (`us-east-1`) | AWS region |
| `vanta` | no (null) | `{ aws_account_id, external_id }` from Vanta |

| Output | Use |
|---|---|
| `site_url` | Open in a browser |
| `api_url` | Base URL; `<api_url>health` is public |
| `github_plan_role_arn` | GitHub variable `AWS_PLAN_ROLE_ARN` |
| `github_apply_role_arn` | GitHub variable `AWS_APPLY_ROLE_ARN` |
| `audit_log_bucket` | Where CloudTrail and Config logs land |
| `vanta_role_arn` | Paste into Vanta (null until `vanta` is set) |

### CI jobs

| Job | Trigger | AWS role | What it does |
|---|---|---|---|
| Static checks and tests | Every run | none | `fmt`, `init` + `validate` + `test` for each module, pytest, Checkov |
| Plan (read-only) | Pull request to `main` | plan | `terraform plan`, then posts the plan to the PR |
| Drift check (read-only) | Daily at 06:17 UTC | plan | `plan -detailed-exitcode`; fails if AWS no longer matches `main` |
| Apply (protected environment) | Push to `main`, or a manual run | apply, in the `dev` environment | `terraform apply` |

## Not done yet

- **Not applied to AWS.** No `bootstrap`, `envs/dev` or drift scenario has been run against a real account, so nothing AWS-side has been checked. That includes the KMS key policies, the CloudTrail and Config bucket permissions, Security Hub's standard ARN and the Vanta role.
- **GitHub isn't configured.**
  - Branch protection isn't set on `main`.
  - The `dev` environment has no required reviewers. GitHub creates it on the first apply run, and it stays unprotected until a reviewer is added.
  - The repository variables and secrets aren't set.
  
  Until these are in place, the Apply job fails on every push to `main`, and the workflow runs since the first push haven't been reviewed.
- **No evidence yet.** Vanta isn't connected and Prowler hasn't been run, so `compliance/evidence/` is empty.
- **Manual controls aren't done.** IAM Identity Center and root MFA (SPEC.md calls these "manual") are console steps that haven't been done yet.
- **Out of scope, as SPEC.md says:** a production environment or multi-account AWS Organization, a custom domain with an ACM certificate, WAF, CloudFront access logs, real customer data, and a formal SOC 2 audit.
