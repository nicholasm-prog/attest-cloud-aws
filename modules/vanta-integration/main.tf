# Read-only role that Vanta's scanner assumes to test this account.
# Vanta can read configuration (SecurityAudit) but is explicitly denied
# reading customer data (SOC 2 CC6.1, least privilege for vendors / CC9.2).

data "aws_partition" "current" {}

data "aws_iam_policy_document" "vanta_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = ["arn:${data.aws_partition.current.partition}:iam::${var.vanta_aws_account_id}:root"]
    }

    condition {
      test     = "StringEquals"
      variable = "sts:ExternalId"
      values   = [var.vanta_external_id]
    }
  }
}

resource "aws_iam_role" "vanta" {
  name               = "vanta-auditor"
  description        = "Read-only role for the Vanta compliance scanner"
  assume_role_policy = data.aws_iam_policy_document.vanta_assume.json
}

resource "aws_iam_role_policy_attachment" "security_audit" {
  role       = aws_iam_role.vanta.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/SecurityAudit"
}

data "aws_iam_policy_document" "deny_data_access" {
  statement {
    sid    = "DenyCustomerDataReads"
    effect = "Deny"
    actions = [
      "s3:GetObject",
      "dynamodb:GetItem",
      "dynamodb:BatchGetItem",
      "dynamodb:Query",
      "dynamodb:Scan",
      "kms:Decrypt",
      "secretsmanager:GetSecretValue",
      "ssm:GetParameter",
      "ssm:GetParameters",
      "ssm:GetParametersByPath",
      "logs:GetLogEvents",
      "logs:FilterLogEvents",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "deny_data_access" {
  name   = "deny-customer-data-reads"
  role   = aws_iam_role.vanta.id
  policy = data.aws_iam_policy_document.deny_data_access.json
}
