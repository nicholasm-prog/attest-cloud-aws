# Change Management Policy

**Owner:** Project owner · **Review:** every 12 months · **SOC 2:** CC8.1

## Purpose
Make sure every change to infrastructure is planned, reviewed, tested and traceable.

## Rules
1. **All infrastructure changes are made in Terraform** in this repository. Console changes are allowed only in an emergency (see 6).
2. **Every change goes through a pull request** to `main`. Direct pushes to `main` are blocked by branch protection.
3. **Automated checks must pass** before merging: `terraform fmt`, module tests, Lambda tests, Checkov, and a successful `terraform plan`, which is posted on the PR.
4. **One approving review is required.** The reviewer reads the plan, not just the code.
5. **Deployment** happens automatically on merge, in the protected `dev` GitHub environment, which needs a reviewer's approval before it runs. The deploy role can't be used from anywhere else.
6. **Emergency changes** may be made in the console to stop an active incident. Within 1 business day, they must be written into Terraform through a normal PR, and the incident record must link to it.
7. **Drift:** a `terraform plan` that shows changes nobody made through a PR is treated as a security event and investigated under the Incident Response Policy.
8. **Evidence:** PRs, review approvals, CI runs and plan comments are kept in GitHub. CloudTrail records the AWS side.
