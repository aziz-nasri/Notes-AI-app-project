terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "s3" {
    key          = "baseline/terraform.tfstate"
    region       = "eu-west-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "eu-west-1"

  default_tags {
    tags = { Project = "notes-ai", Environment = "baseline", ManagedBy = "terraform" }
  }
}

module "stack" {
  source = "../../modules/stack"

  environment = "baseline"
  full_stack  = false # turn on only for a drift test window
}

# Keep existing resources after the refactor.
moved {
  from = module.network
  to   = module.stack.module.network
}

moved {
  from = module.security
  to   = module.stack.module.security
}