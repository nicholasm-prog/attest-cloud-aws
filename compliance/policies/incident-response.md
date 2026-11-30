# Incident Response Policy

**Owner:** Project owner · **Review:** every 12 months, and after every incident · **SOC 2:** CC7.3–CC7.5

## Purpose
Detect, contain and learn from security events in a consistent way.

## Detection
Alerts arrive by email from the `attestcloud-security-alerts` SNS topic (CloudTrail alarms and Lambda errors), from GuardDuty and Security Hub findings, and from failing Vanta tests.

## Severity
| Level | Examples | Respond within |
|---|---|---|
| High | Root user used unexpectedly, CloudTrail stopped, KMS key disabled, GuardDuty high finding | 1 hour |
| Medium | IAM policy changed outside Terraform, console login without MFA, public resource found | 1 business day |
| Low | Failing best-practice check, Lambda error spike | 5 business days |

## Steps
1. **Triage:** confirm the alert is real and set the severity.
2. **Contain:** for example, revoke sessions, disable a key, restart CloudTrail logging, or block public access.
3. **Fix:** make the permanent fix in Terraform through a PR (see the Change Management Policy).
4. **Record:** write a short report in `compliance/evidence/incidents/YYYY-MM-DD-<name>.md`: what happened, timeline, impact, root cause, fix, follow-ups.
5. **Learn:** add a test, alarm or Checkov rule so the same thing is caught earlier next time.

## Testing
Run one tabletop exercise a year. The drift scenarios in `compliance/drift-scenarios/` can be used as a live drill.
