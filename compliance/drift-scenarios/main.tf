# DELIBERATELY NON-COMPLIANT. For the drift-and-fix demo only.
# Never reference this from envs/. CI and Checkov skip this folder.
#
#   terraform init && terraform apply     # create the bad resources
#   ...wait for Vanta / run Prowler, take screenshots of the failures...
#   terraform destroy                     # fix, then re-scan and screenshot the passes

terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Project      = "attestcloud"
      Environment  = "drift-demo"
      VantaNonProd = "true"
    }
  }
}

data "aws_caller_identity" "current" {}

# 1. Bucket with its public access block turned off and no versioning.
#    (The account-level block from security-baseline still stops real public access.)
resource "aws_s3_bucket" "drift" {
  bucket        = "attestcloud-drift-demo-${data.aws_caller_identity.current.account_id}"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "drift" {
  bucket                  = aws_s3_bucket.drift.id
  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

# 2. IAM user with admin rights attached directly and no MFA.
#    No password or access key is created, so it can't actually sign in.
resource "aws_iam_user" "drift" {
  name          = "attestcloud-drift-demo-user"
  force_destroy = true
}

resource "aws_iam_user_policy_attachment" "drift" {
  user       = aws_iam_user.drift.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

# 3. Log group with no retention and no encryption.
resource "aws_cloudwatch_log_group" "drift" {
  name = "/attestcloud/drift-demo"
}

# 4. Security group open to the world on SSH, in the default VPC if there is one.
data "aws_vpc" "default" {
  default = true
}

resource "aws_security_group" "drift" {
  name        = "attestcloud-drift-demo-open-ssh"
  description = "Drift demo: SSH open to the internet"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH from anywhere"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
