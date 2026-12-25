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

module "network" {
  source = "../../modules/network"

  name                       = "notes-ai-app-ephemeral"
  enable_interface_endpoints = true
}