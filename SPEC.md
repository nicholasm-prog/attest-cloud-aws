# The AttestCloud project

From the project owner.

## How SOC 2 compliance usually works

Most small teams preparing for SOC 2 run AWS by hand. Engineers change settings in the console, and a spreadsheet lists the controls. In the weeks before an audit, someone collects screenshots to prove each control was in place. The evidence shows one moment in time. Between audits, nobody notices when a setting drifts: logging gets turned off, a bucket becomes public, or an IAM user gets admin rights.

A control is in one of four states:
- **Passing:** it's in place and a scanner confirms it.
- **Failing:** a scanner says it's missing or broken.
- **Accepted gap:** it's missing on purpose, with a written reason, as `compliance/control-matrix.md` explains.
- **Manual:** it can't be set in Terraform, such as root MFA or IAM Identity Center, so it's done once in the console and checked by Vanta or Prowler.

## The project

AttestCloud is an AWS account where every control is Terraform code and the evidence is produced continuously. For each control it should:

- define the control in a Terraform module and test it with `terraform test`
- map it to a SOC 2 Trust Services Criterion in the control matrix
- have it checked continuously by AWS Config, Security Hub and Vanta, with Prowler as the free alternative
- when it breaks, detect the drift, alert a person, and fix it through a reviewed change

The goal is a SOC 2 readiness review where the evidence comes from the system itself, not from screenshots collected the week before.

## What a reviewer needs to see

- The control matrix, with the state of each control: passing, failing, accepted gap or manual.
- Each control in full: its Terraform, its test, the scanner check that confirms it, and the saved evidence.
- The drift-and-fix loop, step by step: a control breaks, an alarm fires, the scanners fail, the daily drift check fails, a reviewed apply restores it, and an incident report records it.
- The policies, read-only. They change only through a pull request.

## Rules

- **Every change goes through review.** No change reaches AWS without a pull request approved by a reviewer. The apply role can only be assumed from the protected `dev` GitHub environment. This is enforced by the role's trust policy, not by convention, so it holds even if someone tries to apply from anywhere else.
- **The criteria come first.** The AICPA Trust Services Criteria define what must be true. CIS AWS Foundations and AWS Foundational Security Best Practices supply the technical detail the criteria leave open.
- **Every exception is written down.** Each skipped Checkov check carries its reason next to the resource, and each missing control is listed in the control matrix under "Known gaps".
- **Broken examples stay out of the real environment.** `compliance/drift-scenarios/` is deliberately non-compliant, for the demo only. It must never be referenced from `envs/dev/` or applied by CI.
- **Vendors get the least access.** Vanta's role reads configuration only and is explicitly denied customer data.
- **No secrets in the repository.** People sign in through IAM Identity Center with MFA, CI through OIDC, and Vanta through an external ID.
- **Costs stay within the AWS Free Plan credits.** Amounts are in US dollars, and a $25/month budget alert is part of the baseline (raised from $10 for the `ai-gateway` VPC endpoint).

## Our records

Everything is in this repository, described in [TECH_STACK.md](TECH_STACK.md):
- the Terraform modules and the `dev` environment
- the SOC 2 control matrix and the policies in `compliance/`
- the CI pipeline
- the brand assets

Exported scanner reports, access reviews, restore drills and incident reports go in `compliance/evidence/`.

## Not for now

- No production environment and no multi-account AWS Organization. There's one `dev` account in one region.
- No custom domain, WAF or CloudFront access logs. These are listed as known gaps.
- No real customer data. The demo API stores sample items only.
- No formal SOC 2 audit. This project demonstrates readiness, not a CPA's attestation.
