<p align="center"><img src="brand/logo.svg" alt="AttestCloud" width="300"></p>

<p align="center"><strong>Compliant by default. Provable on demand.</strong></p>

AttestCloud is AWS infrastructure written in Terraform that is built to pass SOC 2 checks, plus the evidence that it does. Every control is code, every change is reviewed, and drift is caught and reverted.

- **What's built:** [TECH_STACK.md](TECH_STACK.md)
- **How it maps to SOC 2:** [compliance/control-matrix.md](compliance/control-matrix.md)
- **Policies:** [compliance/policies/](compliance/policies/)
- **Drift-and-fix demo:** [compliance/drift-scenarios/](compliance/drift-scenarios/)

```
modules/
  security-baseline      CloudTrail, Config, GuardDuty, Security Hub, alarms, KMS, password policy, budget
  iam-identity           GitHub OIDC: read-only plan role, approval-gated apply role
  network                private VPC, no NAT, gateway endpoints, flow logs
  secure-serverless-app  CloudFront + private S3 site, HTTP API -> Lambda -> DynamoDB (KMS, PITR)
  vanta-integration      read-only auditor role for Vanta, denied customer data
  ai-gateway             Amazon Bedrock behind IAM auth: one in-region model, guardrail, PrivateLink, encrypted logs
envs/dev/                composes the modules
bootstrap/               remote state bucket (run once)
```

## Setup

### 0. Prerequisites (one-time, in the AWS console)
1. Create the AWS account. Turn on **MFA for the root user**, then stop using root.
2. Turn on **IAM Identity Center**. Create a user for yourself with MFA, and give it the `AdministratorAccess` permission set.
3. Install Terraform (1.10 or later), the AWS CLI v2, and [uv](https://docs.astral.sh/uv/).
4. Run `aws configure sso` (name the profile `attestcloud-admin`), then `aws sso login --profile attestcloud-admin`.

### 1. Remote state
```powershell
$env:AWS_PROFILE = "attestcloud-admin"
terraform -chdir=bootstrap init
terraform -chdir=bootstrap apply -var="owner=your-github-handle"
```

### 2. Dev environment
```powershell
Copy-Item envs/dev/backend.hcl.example envs/dev/backend.hcl          # fill in from bootstrap outputs
Copy-Item envs/dev/terraform.tfvars.example envs/dev/terraform.tfvars # fill in
terraform -chdir=envs/dev init -backend-config=backend.hcl
terraform -chdir=envs/dev apply
```
Then **confirm the SNS subscription email** so alarms reach you, and open the `site_url` output.

### 3. GitHub
1. Push this repository to GitHub.
2. Protect `main` with a branch ruleset (**Settings → Rules → Rulesets**), with an empty bypass list:
   - restrict deletions and block force pushes
   - require a pull request (0 approvals with one maintainer, 1 once there are two)
   - require the **Static checks and tests** and **Secret scan** checks, on an up-to-date branch
3. Create the environment **dev**:
   - add yourself as a required reviewer
   - untick "Allow administrators to bypass"
   - allow deployments from `main` only
4. Add these repository **variables**: `AWS_PLAN_ROLE_ARN` and `AWS_APPLY_ROLE_ARN` (from the outputs), `TF_STATE_BUCKET`, `TF_STATE_KMS_KEY_ARN`, `OWNER` (a handle, not an email).
5. Add these repository **secrets**: `ALERT_EMAIL`, and optionally `TF_VAR_VANTA`.
6. Under **Settings → Code security**, turn on **secret scanning** and **push protection**.
7. Under **Settings → Actions → General**, require approval to run workflows for all outside collaborators.

From now on, change infrastructure only through pull requests.

### 4. Prove it
- **Free:** run `uvx prowler aws --compliance soc2_aws --output-formats html`, and save the report in `compliance/evidence/prowler/`.
- **Vanta:** fill in `vanta` in `terraform.tfvars`, apply, and paste the `vanta_role_arn` output into Vanta. Connect GitHub in Vanta too.
- Run the [drift scenarios](compliance/drift-scenarios/README.md), and capture the failing and passing results.

## Local checks
```powershell
git config core.hooksPath .githooks   # once per clone: runs the checks before every commit
uv run python scripts/check.py        # every check: fmt, validate, terraform test, pytest, Checkov
```
See [PROCESS.md](PROCESS.md) for how changes are planned, checked and committed.

## Cost
This is designed to stay within the AWS Free Plan credits: no NAT Gateway, EC2, RDS or EKS. The ongoing costs are a few KMS keys (about $1/month each), and GuardDuty, Security Hub and Config after their trials (usually a few dollars a month at this size). The `ai-gateway` VPC endpoint adds about $7.30/month, plus Bedrock tokens per call. A $25 budget alert is built in.

## Teardown
```powershell
aws dynamodb update-table --table-name attestcloud-items --no-deletion-protection-enabled
terraform -chdir=envs/dev destroy
```
The audit log and state buckets are versioned. Empty them in the console before destroying `bootstrap/`.
