locals {
  name_prefix        = "attestcloud"
  log_retention_days = 365
  repo_root          = "${path.root}/../.."
}

module "security_baseline" {
  source = "../../modules/security-baseline"

  name_prefix        = local.name_prefix
  alert_email        = var.alert_email
  monthly_budget_usd = var.monthly_budget_usd
  log_retention_days = local.log_retention_days
}

module "iam_identity" {
  source = "../../modules/iam-identity"

  name_prefix              = local.name_prefix
  github_repository        = var.github_repository
  github_apply_environment = "dev"
  state_bucket_arn         = "arn:aws:s3:::${var.state_bucket_name}"
  state_kms_key_arn        = var.state_kms_key_arn
}

module "network" {
  source = "../../modules/network"

  name_prefix        = local.name_prefix
  vpc_cidr           = "10.20.0.0/16"
  logs_kms_key_arn   = module.security_baseline.logs_kms_key_arn
  log_retention_days = local.log_retention_days
}

module "app" {
  source = "../../modules/secure-serverless-app"

  name_prefix               = local.name_prefix
  lambda_source_dir         = "${local.repo_root}/app/lambda"
  site_source_dir           = "${local.repo_root}/app/site"
  build_dir                 = "${path.root}/.build"
  vpc_id                    = module.network.vpc_id
  private_subnet_ids        = module.network.private_subnet_ids
  dynamodb_prefix_list_id   = module.network.dynamodb_prefix_list_id
  log_retention_days        = local.log_retention_days
  security_alerts_topic_arn = module.security_baseline.security_alerts_topic_arn
}

# Created only once you've filled in `vanta` in terraform.tfvars.
module "vanta" {
  source = "../../modules/vanta-integration"
  count  = var.vanta == null ? 0 : 1

  vanta_aws_account_id = var.vanta.aws_account_id
  vanta_external_id    = var.vanta.external_id
}
