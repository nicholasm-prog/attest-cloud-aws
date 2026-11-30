# Process

## Setup

1. Install Terraform 1.17.2 (the version CI uses), the AWS CLI v2 and uv. The checks look for Terraform on PATH, or at the path in the `TERRAFORM` environment variable.
2. Run `uv sync` at the repo root. It installs Python 3.12, boto3, pytest and Checkov into `.venv`.
3. Run `git config core.hooksPath .githooks` once per clone. This turns on the pre-commit hook.

On Windows, keep the repo in a short folder path, or set `UV_PROJECT_ENVIRONMENT` to a short folder. Otherwise files deep inside `.venv` can pass the 260-character path limit and be silently left out (see [STATUS.md](STATUS.md)).

## Checks

`uv run python scripts/check.py` runs every check, offline, with no AWS account. It takes about 3 minutes:

- **Terraform:**
  - `terraform fmt -check -recursive`
  - `init` and `validate` in each module, `envs/dev`, `bootstrap` and `compliance/drift-scenarios`
  - `terraform test` in each module
- **Python:** pytest for the Lambda.
- **Security:** Checkov, with `.checkov.yaml`.

It runs them all, prints a summary, and fails if any one fails.

- **Pre-commit hook:** `.githooks/pre-commit` runs `scripts/check.py` on every commit.
- **CI:** CI's "Static checks and tests" job runs the same script on every pull request and push. A separate "Secret scan" job runs gitleaks over the full git history. After both pass, CI posts the list of changing resources from `terraform plan` on the PR.

## Planning

When asked to plan, as in "Please plan the WAF work", write the plan to `PLAN.md` and write no code.

- Split the work into phases, usually 3 to 6, each building on the last.
- Give each phase detailed success criteria that you can verify yourself, and write each one as a checkbox. For example:
  - `terraform test` runs that pass, with the assertions they make
  - `terraform plan` output showing the resources and settings expected
  - Checkov results
  - the rows the phase adds or changes in `compliance/control-matrix.md`
- After the change is applied, criteria can also include:
  - AWS CLI commands and their output
  - Prowler or Security Hub results
  - pages checked in the browser
- Then stop and wait until you are asked to implement the plan.

## Implementing

When asked to implement the plan, build every phase in order without stopping. For each phase:

1. Build it, with tests: a `terraform test` run for every new control, and pytest for any Lambda change.
2. Check every success criterion, and fix whatever fails.
3. Update the docs:
   - Tick off the phase's criteria in `PLAN.md`.
   - Update the control matrix if a control was added, changed or accepted as a gap.
   - Update `STATUS.md`.
4. Commit on a feature branch. The pre-commit hook runs the checks; if it fails, fix the problem and commit again.

When the last phase is done, run `uv run python scripts/check.py` and report the results.

Criteria that need AWS, such as anything after an apply, stay unticked until the change has gone through a pull request and the approved apply. Say so in the report.

## Rules

- **Tests:** add tests with each change. Tests never touch a real AWS account; use Terraform's `mock_provider` and override realistic values where the AWS provider validates them, such as ARNs and policy JSON.
- **Every control is in the control matrix.** A new or changed control updates `compliance/control-matrix.md`: the criterion, how it's implemented and the evidence source.
- **Never go around a check.** Never add a Checkov skip, loosen a test assertion or weaken a variable validation just to get a green run.
  - A skip is only for a deliberate decision. Write its reason next to the resource, or in `.checkov.yaml` for account-wide skips. If it leaves a real gap, add a row to "Known gaps".
  - If a check looks wrong, stop and ask.
- **AWS changes go through CI.** After `bootstrap` and the first `envs/dev` apply, never run `terraform apply` or `destroy` against the account from a laptop. Changes reach AWS only through a pull request and the approved apply in the `dev` environment. The only exception is an emergency under `compliance/policies/change-management.md`.
- **Don't run the drift scenarios unless asked.** `compliance/drift-scenarios/` creates deliberately non-compliant resources. Never reference it from `envs/`.
- **Never commit secrets:**
  - no `terraform.tfvars`, `backend.hcl`, `.env` or state files
  - no access keys
  - no unredacted account IDs, emails or ARNs in `compliance/evidence/`
- **The repository is public.** That includes its pull request comments and Actions logs.
  - Mark any variable holding personal or secret data `sensitive = true`, so Terraform masks it in plan output.
  - Tags show in plans, so tag values are handles, not emails.
  - Give secrets only to the CI jobs that talk to AWS, never to the checks job, which runs code from the pull request.
- **Pin actions to full commit hashes**, with the version in a comment. Dependabot proposes updates as pull requests.
- **Commit as you go.** Outside a plan, commit each change once you've checked it, on a feature branch.
- **Never skip hooks.** Never use `git commit --no-verify`. If the hook fails, fix the problem and commit again.
- **Keep `STATUS.md` up to date.** That includes the verified results and what's not done.
- **Run every check before handing work over:** `uv run python scripts/check.py`.
- **Never push unless asked.** A push to `main` triggers the apply job.
- **Everything must work on Windows.** Write commands for PowerShell, and add scripts as Python run with `uv run`, not as Bash scripts.
