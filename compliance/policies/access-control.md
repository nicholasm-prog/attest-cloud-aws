# Access Control Policy

**Owner:** Project owner · **Review:** every 12 months, or after any access-related incident · **SOC 2:** CC6.1–CC6.3, CC9.2

## Purpose
Make sure only authorized people and systems can reach AttestCloud's AWS account and code, with no more access than they need.

## Rules
1. **People sign in through IAM Identity Center with MFA.** IAM users with passwords or access keys are not allowed.
2. **The root user** has MFA, no access keys, and is used only for tasks that need root. Every root sign-in triggers an alarm and must be explained in the change log.
3. **Automation uses short-lived credentials.** GitHub Actions assumes roles through OIDC, and no long-lived keys are stored anywhere.
4. **Least privilege.** Workload roles are scoped to the specific resources they use. Broad roles (Terraform apply) can only be assumed from a protected, reviewed path.
5. **Vendors** get read-only access to configuration and are explicitly denied customer data (for example, the Vanta auditor role).
6. **Access changes** to IAM go through a Terraform pull request with an approving review. Console edits to IAM trigger an alarm and are reverted.
7. **Access review:** every quarter, the owner lists Identity Center users, IAM roles and GitHub collaborators, removes what's no longer needed, and saves the review in `compliance/evidence/`.
8. **Leavers** lose access on their last day: remove them from Identity Center and the GitHub repository.
