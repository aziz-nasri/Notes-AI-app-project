locals {
  name = "notes-ai-app-${var.environment}"
}

data "aws_caller_identity" "current" {}

data "aws_iam_policy" "boundary" {
  name = "gha-notes-ai-boundary"
}

data "aws_kms_alias" "artifacts" {
  name = "alias/notes-ai-artifacts"
}

data "aws_iam_role" "apply" {
  name = "gha-notes-ai-apply-ephemeral"
}

module "network" {
  source = "../network"

  name                       = local.name
  enable_interface_endpoints = var.full_stack
  flow_log_bucket_arn        = "arn:aws:s3:::notes-ai-logs-${data.aws_caller_identity.current.account_id}"
}

module "security" {
  source = "../security"

  name                       = local.name
  environment                = var.environment
  vpc_id                     = module.network.vpc_id
  endpoint_security_group_id = module.network.endpoint_security_group_id
  s3_prefix_list_id          = module.network.s3_prefix_list_id
  permissions_boundary_arn   = data.aws_iam_policy.boundary.arn
  artifacts_kms_key_arn      = data.aws_kms_alias.artifacts.target_key_arn
  db_secret_arn              = one(module.data[*].db_secret_arn)
}

module "data" {
  source = "../data"
  count  = var.full_stack ? 1 : 0

  name                  = local.name
  environment           = var.environment
  subnet_ids            = module.network.data_subnet_ids
  db_security_group_id  = module.security.db_security_group_id
  artifacts_kms_key_arn = data.aws_kms_alias.artifacts.target_key_arn
  publisher_arns        = concat([data.aws_iam_role.apply.arn], var.extra_publisher_arns)
}

module "edge" {
  source = "../edge"
  count  = var.full_stack ? 1 : 0

  name                  = local.name
  environment           = var.environment
  vpc_id                = module.network.vpc_id
  alb_subnet_ids        = module.network.alb_subnet_ids
  alb_security_group_id = module.security.alb_security_group_id
  app_security_group_id = module.security.app_security_group_id
  enable_cloudfront     = var.enable_cloudfront
}

module "ai_endpoints" {
  source = "../ai-endpoint"
  count  = var.full_stack && var.enable_bedrock ? 1 : 0

  name              = local.name
  vpc_id            = module.network.vpc_id
  subnet_ids        = module.network.app_subnet_ids
  security_group_id = module.network.endpoint_security_group_id
  app_role_arn      = module.security.app_role_arn
  model_arns        = module.security.bedrock_arns
}

module "compute" {
  source = "../compute"
  count  = var.full_stack && var.app_bundle_key != null ? 1 : 0

  name                  = local.name
  environment           = var.environment
  subnet_ids            = module.network.app_subnet_ids
  security_group_id     = module.security.app_security_group_id
  instance_profile_name = module.security.instance_profile_name
  artifacts_bucket      = module.data[0].artifacts_bucket
  bundle_key            = var.app_bundle_key
  ai_provider           = var.enable_bedrock ? "bedrock" : "mock"
  target_group_arns     = [module.edge[0].target_group_arn]

  # Endpoints, permissions, database and keys must exist before boot.
  depends_on = [module.network, module.security, module.data, module.edge, module.ai_endpoints]
}