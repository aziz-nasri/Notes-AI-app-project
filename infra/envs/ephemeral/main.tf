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

variable "app_bundle_key" {
  type        = string
  description = "Bundle to run. Leave null until one is uploaded."
  default     = null
}

variable "enable_bedrock" {
  type        = bool
  description = "Off until AWS account verification is resolved"
  default     = false
}

variable "enable_cloudfront" {
  type        = bool
  description = "Off until AWS account verification is resolved"
  default     = false
}

variable "extra_publisher_arns" {
  type        = list(string)
  description = "IAM users or roles that may upload artifacts besides CI"
  default     = []
}

module "stack" {
  source = "../../modules/stack"

  environment          = "ephemeral"
  full_stack           = true
  app_bundle_key       = var.app_bundle_key
  enable_bedrock       = var.enable_bedrock
  enable_cloudfront    = var.enable_cloudfront
  extra_publisher_arns = var.extra_publisher_arns
}

output "edge" {
  description = "Values needed to reach and test the app"
  value       = module.stack.edge
}

output "artifacts_bucket" {
  description = "Artifact bucket"
  value       = module.stack.artifacts_bucket
}

moved {
  from = module.network
  to   = module.stack.module.network
}

moved {
  from = module.security
  to   = module.stack.module.security
}

moved {
  from = module.data
  to   = module.stack.module.data[0]
}

moved {
  from = module.edge
  to   = module.stack.module.edge[0]
}

moved {
  from = module.compute[0]
  to   = module.stack.module.compute[0]
}