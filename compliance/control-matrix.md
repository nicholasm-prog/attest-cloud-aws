# SOC 2 control matrix

Maps the SOC 2 Trust Services Criteria (2017, revised points of focus 2022) to what this repository implements, and where the evidence comes from. Scope: the AttestCloud `dev` AWS account and this GitHub repository.

**Evidence sources:** **TF** = Terraform code in this repo · **V** = Vanta test · **P** = Prowler `soc2_aws` check · **GH** = GitHub settings/history · **Doc** = policy in `compliance/policies/`

## Control environment and governance (CC1–CC5)

| Criterion | Control | Implemented by | Evidence |
|---|---|---|---|
| CC1.3 / CC2.1 | Every resource has an accountable owner | `default_tags` (`Owner`, `VantaOwner`) in `envs/dev/versions.tf` | TF, V (resource ownership tests) |
| CC2.2 | Security policies written and versioned | `compliance/policies/*.md`, changed only via PR | Doc, GH |
| CC3.2 | Risks identified and accepted explicitly | "Known gaps" below; `.checkov.yaml` skip list with reasons | Doc, TF |
| CC5.2 | Technology controls defined as code | All infrastructure in Terraform modules | TF |

## Logical and physical access (CC6)

| Criterion | Control | Implemented by | Evidence |
|---|---|---|---|
| CC6.1 | Strong password policy | `security-baseline`: `aws_iam_account_password_policy` | TF, V, P |
| CC6.1 | No long-lived CI credentials | `iam-identity`: GitHub OIDC provider + roles | TF, V (IAM user/access key tests) |
| CC6.1 | Least privilege for workloads | `secure-serverless-app`: Lambda role limited to Scan/PutItem on one table | TF, P |
| CC6.1 | API data routes require authentication | `secure-serverless-app`: `authorization_type = "AWS_IAM"` on `/items` | TF |
| CC6.1 | Human access via SSO with MFA, root MFA | IAM Identity Center + root MFA (set up in the console, see README) | V (MFA tests), P |
| CC6.2 / CC6.3 | Access changes are reviewed | IAM changes only through Terraform PRs; `iam-policy-changes` alarm catches console edits | GH, TF |
| CC6.6 | No public data stores | Account-level and bucket-level S3 public access blocks; CloudFront OAC | TF, V, P |
| CC6.6 | Network isolation | `network`: private subnets, no IGW/NAT, default SG with no rules | TF, P |
| CC6.6 | External access is detected | IAM Access Analyzer | TF, V |
| CC6.1 | AI use is limited to one approved model and approved callers | `ai-gateway`: IAM and the VPC endpoint policy allow `bedrock:InvokeModel` on one foundation-model ARN only; `POST /ai/ask` requires IAM (SigV4) auth | TF |
| CC6.6 | AI traffic never uses the public internet | `ai-gateway`: `bedrock-runtime` interface VPC endpoint with private DNS; the gateway Lambda's only egress is HTTPS to it | TF |
| CC6.7 | Encryption at rest | KMS keys with rotation for logs, state and app data; default EBS encryption | TF, V, P |
| CC6.7 | Encryption in transit | Bucket policies deny non-TLS; CloudFront redirects to HTTPS | TF, P |
| CC6.8 | Malicious activity detected | GuardDuty | TF, V |
| CC9.2 | Vendor access is least privilege | `vanta-integration`: SecurityAudit + explicit deny on data reads | TF |

## System operations (CC7)

| Criterion | Control | Implemented by | Evidence |
|---|---|---|---|
| CC7.1 | Configuration is monitored | AWS Config recorder (all resources); Security Hub FSBP standard | TF, V, P |
| CC7.2 | Audit logging | CloudTrail: all regions, log file validation, KMS, CloudWatch Logs | TF, V, P |
| CC7.2 | Logs retained ≥ 1 year | 365-day retention on log groups; S3 lifecycle | TF, V |
| CC7.2 | Network and app logging | VPC Flow Logs, API Gateway access logs, Lambda JSON logs, X-Ray | TF |
| CC7.2 | AI usage is logged | Bedrock model invocation logging (caller, model, prompt, answer) to a KMS-encrypted log group kept 365 days; the gateway's own logs hold metadata only | TF |
| CC7.3 | Security events alert a person | 5 CloudTrail metric alarms + Lambda error alarm → SNS → email | TF, V |
| CC7.4 / CC7.5 | Incidents handled consistently | `policies/incident-response.md` | Doc |

## Change management (CC8)

| Criterion | Control | Implemented by | Evidence |
|---|---|---|---|
| CC8.1 | Changes go through a pull request | `main` ruleset: PR required, squash merges only, no force pushes or deletion, no bypass | GH, V (GitHub tests) |
| CC8.1 | Changes are tested before release | CI: `fmt`, `terraform test`, Checkov, pytest, plan posted on the PR | GH |
| CC8.1 | Separation of duties for deploys | Read-only plan role for PRs; apply role only from the protected `dev` environment | TF, GH |
| CC8.1 | No secrets enter the repository | gitleaks over full history on every PR and push; `.gitignore` for tfvars, backend config, state and `.env` | GH |
| CC8.1 | CI supply chain is controlled | Actions pinned to commit SHAs; Dependabot updates via reviewed PRs; secrets only in jobs that talk to AWS | GH |
| CC8.1 | Drift is detected and reverted | Daily drift-check job (`plan -detailed-exitcode`), Vanta/Prowler scans; revert via manual apply; see `drift-scenarios/` | GH, V, P |

## Confidentiality (C1)

| Criterion | Control | Implemented by | Evidence |
|---|---|---|---|
| C1.1 | Data sent to AI stays in the region and with AWS | `ai-gateway`: only in-region model IDs pass validation (cross-region and global inference profiles are rejected); per AWS's Bedrock terms, prompts are not stored, not used for training and not shared with model providers | TF, Doc (AWS Bedrock data protection page, AWS Artifact SOC report) |
| C1.1 | Secrets and sensitive identifiers never reach the model | Bedrock Guardrail on every call: blocks credentials, government IDs and payment/bank numbers; masks emails, phones, addresses and names; prompt-attack filter at HIGH; pinned guardrail version | TF |
| C1.1 | AI prompts and answers are protected at rest | Customer-managed KMS key (rotated) for invocation logs, gateway logs, Lambda environment and the guardrail | TF |

## Availability (A1)

| Criterion | Control | Implemented by | Evidence |
|---|---|---|---|
| A1.1 | Capacity and abuse limits | API throttling (5 req/s, burst 10), Lambda concurrency caps (app 5, AI gateway 2), AI prompt and output-token caps, cost budget | TF |
| A1.2 | Backups | DynamoDB point-in-time recovery + deletion protection; S3 versioning | TF, V, P |
| A1.3 | Recovery is tested | Restore drill in `policies/backup-and-recovery.md` | Doc, evidence screenshots |

## Known gaps (accepted risks)

| Gap | Why accepted | How to close |
|---|---|---|
| No WAF on CloudFront or the API | About $5+/month minimum; demo has no sensitive public endpoints | Add `aws_wafv2_web_acl` with AWS managed rule groups |
| No CloudFront access logs | Needs an ACL-enabled log bucket | Use CloudFront standard logging v2 to CloudWatch Logs |
| Default `*.cloudfront.net` certificate allows older TLS | No custom domain | Custom domain + ACM certificate, `minimum_protocol_version = "TLSv1.2_2021"` |
| Audit bucket has no Object Lock | Keeps `terraform destroy` working in a learning account | Enable Object Lock in GOVERNANCE or COMPLIANCE mode |
| Single region; workloads, logs and security tooling in one member account | An AWS Organization exists (management, identity and workload accounts), but log archive and security tooling aren't split into their own accounts yet | Add log-archive and security accounts; aggregate CloudTrail, Config and Security Hub there |
| No organization-wide policy restricting Bedrock to approved models and regions | The management account isn't managed by this repository; inside the workload account, IAM and the endpoint policy already restrict it | Add a service control policy (SCP) in the management account denying Bedrock outside us-east-1 and the approved model |
| Lambda code not signed | Needs AWS Signer setup | `aws_signer_signing_profile` + `code_signing_config_arn` |
| Single maintainer approves their own deployments (`dev` has Prevent self-review off), and pull requests need 0 approvals | One-person project: GitHub won't let an author approve their own PR. Every change still goes through a PR with required checks, and every apply needs an explicit, logged approval that admins can't bypass | Add a second reviewer, require 1 PR approval, and turn on Prevent self-review |
| Apply runs a fresh plan, not the plan reviewed on the PR | Simpler pipeline; the concurrency group serializes runs and the `dev` approval gate shows the job | Save the PR plan as an artifact and apply that exact plan file |
| Public repository: Actions logs show full plans (account ID, ARNs) | Portfolio project; sensitive variables are masked, and PR comments list resources only | Make the repository private |
