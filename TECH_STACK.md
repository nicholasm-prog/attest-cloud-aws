# Tech stack

AttestCloud is AWS infrastructure written in Terraform that is built to pass SOC 2 checks and that proves it with evidence from Vanta and Prowler.

- `bootstrap/`: run once, from a laptop. Creates the S3 bucket for Terraform state, with versioning, KMS encryption, a public access block and S3 native state locking (`use_lockfile = true`; no DynamoDB table). Its own state stays local and is never committed.
- `modules/`: one module per concern: `security-baseline`, `iam-identity`, `network`, `secure-serverless-app`, `vanta-integration` and `ai-gateway` (governed access to Amazon Bedrock: one allow-listed in-region model, a guardrail, a private endpoint, encrypted invocation logs). Each module has `main.tf`, `variables.tf`, `outputs.tf`, `versions.tf` and a `README.md`.
  - Every variable has a `type`, a one-line `description` and, where it makes sense, a `validation` block.
  - Security settings are not inputs. Encryption, logging, public access blocks, backups and TLS are always on and cannot be switched off with a variable.
  - Every resource that stores data uses a customer-managed KMS key from the module.
- `envs/dev/`: the only environment for now. It composes the modules, sets the S3 backend and tags every resource through the provider's `default_tags`: `Project`, `Environment`, `Owner`, plus Vanta's tags `VantaOwner`, `VantaDescription`, `VantaContainsUserData` and `VantaNonProd`.
- `app/`: the workload being audited. A static site in S3 behind CloudFront (Origin Access Control, TLS only), and Python Lambda functions behind API Gateway that store data in DynamoDB with point-in-time recovery on. Each Lambda has its own least-privilege IAM role. Terraform packages the Lambda code with `archive_file`; there is no separate build tool.
- `.github/workflows/`: GitHub Actions sign in to AWS through OIDC, so there are no stored access keys.
  - On every pull request: a gitleaks secret scan, and `scripts/check.py` (fmt, validate, `terraform test`, pytest, Checkov), then a `plan` whose list of changing resources is posted as a PR comment.
  - Third-party actions are pinned to commit SHAs, and Dependabot keeps them, the providers and the Python packages current.
  - Secrets go only to the jobs that talk to AWS.
  - On merge to `main`: `apply`.
  - Branch protection requires one approving review and passing checks. These pull requests are the change-management evidence for SOC 2 CC8.1.
- `compliance/`: the GRC side of the project.
  - `control-matrix.md` maps each SOC 2 criterion to the Terraform resources that meet it.
  - `policies/` holds the written policies (access control, change management, incident response, backup).
  - `evidence/` holds exported Prowler reports (`prowler aws --compliance soc2_aws`) and Vanta screenshots.
- `compliance/drift-scenarios/`: deliberately non-compliant Terraform, such as an unencrypted bucket or disabled logging, used only for the drift-and-fix demo. It is never part of `envs/dev/`, and CI ignores it.
- `modules/*/tests/`: `terraform test` files (`*.tftest.hcl`) for each module, which assert that encryption, logging and the public access block are set. They use Terraform's mock provider, so they need no AWS account. Lambda unit tests live in `app/lambda/tests/` (pytest).
- `brand/`: logos and `brand.md`. READMEs, diagrams and demo slides use these colors.

Terraform 1.10 or later with the AWS provider pinned to `~> 6.0`; versions are pinned in each `versions.tf` and the lock file is committed. Region `us-east-1`. Python 3.12 with uv for the Lambda code and Checkov, all in the root `pyproject.toml`. Prowler runs through `uvx prowler`.

**Credentials:** nothing secret goes in the repo, not even in `.tfvars`.
- Locally, sign in with `aws sso login` and set `AWS_PROFILE` in `.env`, which is git-ignored.
- CI uses the OIDC role created by `iam-identity`.
- Vanta connects through the read-only IAM role created by `vanta-integration`, using the external ID that Vanta gives you.

**Cost:** stay within the Free Plan credits.
- No NAT Gateways, always-on RDS, EKS or EC2 instances that run all day.
- Use VPC endpoints and serverless services instead.
- An AWS Budget alert at $25 (covering the `ai-gateway` endpoint, about $7.30/month) is part of `security-baseline`.
