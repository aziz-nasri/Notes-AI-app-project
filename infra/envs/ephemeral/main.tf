terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "s3" {
    key          = "ephemeral/terraform.tfstate"
    region       = "eu-west-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "eu-west-1"

  default_tags {
    tags = { Project = "notes-ai", Environment = "ephemeral", ManagedBy = "terraform" }
  }
}

data "aws_caller_identity" "current" {}

module "network" {
  source = "../../modules/network"

  name                       = "notes-ai-app-ephemeral"
  enable_interface_endpoints = true
  flow_log_bucket_arn        = "arn:aws:s3:::notes-ai-logs-${data.aws_caller_identity.current.account_id}"
}


data "aws_iam_policy" "boundary" {
  name = "gha-notes-ai-boundary"
}

data "aws_kms_alias" "artifacts" {
  name = "alias/notes-ai-artifacts"
}

module "security" {
  source = "../../modules/security"

  name                       = "notes-ai-app-ephemeral"
  environment                = "ephemeral"
  vpc_id                     = module.network.vpc_id
  endpoint_security_group_id = module.network.endpoint_security_group_id
  s3_prefix_list_id          = module.network.s3_prefix_list_id
  permissions_boundary_arn   = data.aws_iam_policy.boundary.arn
  artifacts_kms_key_arn      = data.aws_kms_alias.artifacts.target_key_arn
}

data "aws_iam_role" "apply" {
  name = "gha-notes-ai-apply-ephemeral"
}

module "data" {
  source = "../../modules/data"

  name                  = "notes-ai-app-ephemeral"
  environment           = "ephemeral"
  subnet_ids            = module.network.data_subnet_ids
  db_security_group_id  = module.security.db_security_group_id
  artifacts_kms_key_arn = data.aws_kms_alias.artifacts.target_key_arn
  publisher_arns        = concat([data.aws_iam_role.apply.arn], var.extra_publisher_arns)
}