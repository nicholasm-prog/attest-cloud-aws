# iam-identity

GitHub Actions sign in to AWS through OIDC, so no access keys are stored in GitHub.

| Role | Who can assume it | Permissions |
|---|---|---|
| `<prefix>-github-plan` | Pull request runs and `main`-branch runs (daily drift check) in `github_repository` | `ReadOnlyAccess` + state bucket read and lock file |
| `<prefix>-github-apply` | Jobs running in the `github_apply_environment` GitHub environment | `AdministratorAccess` |

The apply role is broad because Terraform manages IAM and account settings. The control is the trust policy: only jobs in the protected GitHub environment, which requires an approving reviewer, can use it (SOC 2 CC8.1, separation of duties).

**Human access** uses IAM Identity Center with MFA. Set it up once in the console (it needs AWS Organizations), and don't create IAM users.
