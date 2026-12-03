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
Six modules. Each has `main.tf`, `variables.tf`, `outputs.tf`, `versions.tf`, a `README.md` and `tests/*.tftest.hcl`. Every variable has a type and a description, and most have a validation. Security settings are not inputs.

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
- **`ai-gateway`**: governed access to Amazon Bedrock (managed; no self-hosted model) at `POST /ai/ask`, which requires IAM (SigV4) signing.
  - One model only: the Lambda role and the VPC endpoint policy allow `bedrock:InvokeModel` on a single foundation-model ARN. Cross-region and global inference profiles fail validation, so requests stay in us-east-1.
  - Private path: a `bedrock-runtime` interface endpoint (one AZ, about $7.30/month), and the Lambda's only egress is HTTPS to it.
  - A pinned Bedrock Guardrail version on every call: harmful-content and prompt-attack filters at HIGH; blocks credentials, government IDs and payment/bank numbers; masks emails, phones, addresses and names.
  - Bedrock model invocation logging (prompts and answers) to a KMS-encrypted log group kept 365 days. The Lambda logs only metadata.
  - Limits: prompts up to 4,000 characters, output capped by `max_output_tokens`, concurrency 2, plus an error alarm.

### `envs/dev/`
Composes the modules and sets the S3 backend (bucket and key come from a git-ignored `backend.hcl`).
- Every resource gets these tags: `Project`, `Environment`, `Owner`, `ManagedBy`, `Repository`, `VantaOwner`, `VantaDescription`, `VantaContainsUserData` and `VantaNonProd`.
- The Vanta module is created only when `vanta` is set in `terraform.tfvars`.
- The AI gateway uses `amazon.nova-micro-v1:0` with 512 output tokens. Changing the model is a reviewed change to `envs/dev/main.tf`.
- The provider lock file is committed.

### `app/`
- `app/lambda/handler.py`: routes `GET /health`, `GET /items` (up to 50 items) and `POST /items` (`name`, 1–100 characters), with unit tests in `app/lambda/tests/`.
- `app/ai_gateway/gateway.py`: handles `POST /ai/ask` (`prompt`, 1–4,000 characters), calls Bedrock's Converse API with the guardrail, and never logs prompts or answers. Unit tests are in `app/ai_gateway/tests/`.
- `app/site/index.html`: in AttestCloud's brand. It shows the API's health and lists how the page is protected.

### `.github/workflows/terraform.yml`
Five jobs; the table below shows each trigger. The repository variables and secrets it needs are listed at the top of the file.
- Every action is pinned to a full commit hash.
- Secrets and `TF_VAR_*` go only to the plan, drift and apply jobs, never to the checks job, which runs code from the pull request.
- Checkouts don't keep the GitHub token.
- The PR comment lists only the changing resources, not attribute values.

`.github/dependabot.yml` keeps the actions, the Terraform providers and the uv packages up to date.

### `scripts/check.py` and `.githooks/pre-commit`
- `scripts/check.py` runs every offline check in about 3 minutes, and prints a summary. CI runs it too.
- `.githooks/pre-commit` runs it on every commit. Turn the hook on with `git config core.hooksPath .githooks`; it's on in this clone.

### `compliance/`
- `control-matrix.md`: maps 38 controls to SOC 2 criteria CC1–CC9, C1 and A1, each with its evidence source, plus ten known gaps.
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

Checked locally on 2026-12-02 with `uv run python scripts/check.py` (27 of 27 steps passed, about 3 minutes), using Terraform 1.17.2, AWS provider 6.74.0, uv 0.13.10 and Python 3.12.16:

| Check | Result |
|---|---|
| `terraform fmt -check -recursive` | Clean |
| `terraform validate` (6 modules, `envs/dev`, `bootstrap`, `drift-scenarios`) | All 9 valid |
| `terraform test` (mock providers, no AWS account) | 25 of 25 pass: ai-gateway 7, security-baseline 5, secure-serverless-app 4, iam-identity 3, network 3, vanta-integration 3 |
| pytest | 19 of 19 pass: app API 8, AI gateway 11 |
| Checkov (`.checkov.yaml`) | 437 passed, 0 failed, 13 skipped |
| Mutation check | Widening the AI gateway's Bedrock permission to `"*"` makes its test fail, so the assertion really checks the policy |
| Secret and personal-data scan | No keys, tokens or passwords found. Emails and account IDs are placeholders only (`you@example.com`, `123456789012`) |

Not checked locally: the gitleaks and workflow changes. They run only in GitHub Actions.

The mock-provider tests prove the configuration says the right thing, such as encryption on, IAM auth on `/items`, and the apply role trusting only the `dev` environment. They can't catch problems only AWS would raise, such as a key policy AWS rejects or an IAM permission that's missing at apply time.

## Running it

**Offline checks** (no AWS account needed): `uv run python scripts/check.py`. It needs Terraform on PATH, or its path in `TERRAFORM`.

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
| `monthly_budget_usd` | no (25) | Budget limit; expected spend is about $15–20/month once free trials end |
| `region` | no (`us-east-1`) | AWS region |
| `vanta` | no (null) | `{ aws_account_id, external_id }` from Vanta |

| Output | Use |
|---|---|
| `site_url` | Open in a browser |
| `api_url` | Base URL; `<api_url>health` is public |
| `ai_ask_url` | `POST {"prompt": "..."}` with SigV4 signing to reach Bedrock through the AI gateway |
| `ai_invocation_log_group` | KMS-encrypted log group with Bedrock invocation logs |
| `github_plan_role_arn` | GitHub variable `AWS_PLAN_ROLE_ARN` |
| `github_apply_role_arn` | GitHub variable `AWS_APPLY_ROLE_ARN` |
| `audit_log_bucket` | Where CloudTrail and Config logs land |
| `vanta_role_arn` | Paste into Vanta (null until `vanta` is set) |

### CI jobs

| Job | Trigger | AWS role | What it does |
|---|---|---|---|
| Secret scan | Every run except the daily schedule | none | gitleaks over the full git history |
| Static checks and tests | Every run | none | `scripts/check.py`: fmt, `init` + `validate` for all 9 configurations, `terraform test`, pytest, Checkov |
| Plan (read-only) | Pull request to `main` | plan | `terraform plan`, then posts the list of changing resources to the PR |
| Drift check (read-only) | Daily at 06:17 UTC | plan | `plan -detailed-exitcode`; fails if AWS no longer matches `main` |
| Apply (protected environment) | Push to `main`, or a manual run | apply, in the `dev` environment | `terraform apply` |

## Not done yet

- **Not applied to AWS.** The AWS account exists, but no `bootstrap`, `envs/dev` or drift scenario has been run against it, so nothing AWS-side has been checked.
  - That includes the KMS key policies, the CloudTrail and Config bucket permissions, Security Hub's standard ARN and the Vanta role.
  - For the AI gateway: the guardrail's PII types, the invocation logging role, the endpoint policy, and whether `amazon.nova-micro-v1:0` is enabled for the account.
- **The AWS account is set up as an Organization.** Upgrading to the Paid plan created it, with a management account, an identity (delegated admin) account, and the workload account **Caffeine Driven Development**, which is where Terraform deploys.
- **GitHub is only partly configured.**
  - Done, confirmed through GitHub's API on 2026-11-30: the `dev` environment requires a review from `nicholasm-prog`, admins can't bypass it, and only `main` can deploy. Prevent self-review is off because there's one maintainer; this is listed as a known gap.
  - Done, confirmed through GitHub's API on 2026-11-30: the `main` ruleset is active.
    - Deleting and force-pushing `main` are blocked.
    - Changes need a pull request, with 0 required approvals (one maintainer; human approval happens at the `dev` deployment gate). PRs merge by squash only.
    - `Static checks and tests` and `Secret scan` must pass, on a branch that's up to date with `main`.
  - Add `Plan (read-only)` as a required check once AWS is set up. Until then it fails on every PR.
  - The repository variables and secrets aren't set.
  - Secret scanning, push protection and approval for outside collaborators' workflows aren't turned on.
  
  Until these are in place, the Apply job fails on every push to `main`, and the workflow runs since the first push haven't been reviewed.
- **No evidence yet.** Vanta isn't connected and Prowler hasn't been run, so `compliance/evidence/` is empty.
- **Manual controls are reported done but not yet verified.** You've reported MFA on the AWS Builder ID sign-in and IAM Identity Center set up with an AdministratorAccess permission set. Neither has been checked from the CLI yet: `aws configure sso` is still to do.
- **Out of scope, as SPEC.md says:** a production environment, separate log-archive and security accounts, an organization-wide Bedrock policy (SCP), a custom domain with an ACM certificate, WAF, CloudFront access logs, real customer data, and a formal SOC 2 audit.
