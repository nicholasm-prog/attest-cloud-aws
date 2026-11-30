terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.7"
    }
  }

  # Bucket and KMS key come from backend.hcl (git-ignored):
  #   terraform init -backend-config=backend.hcl
  backend "s3" {
    key          = "envs/dev/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.region

  default_tags {
    tags = {
      Project               = "attestcloud"
      Environment           = "dev"
      Owner                 = var.owner
      ManagedBy             = "terraform"
      Repository            = var.github_repository
      VantaOwner            = var.owner
      VantaDescription      = "AttestCloud dev environment: SOC 2 demo infrastructure"
      VantaContainsUserData = "false"
      VantaNonProd          = "true"
    }
  }
}
