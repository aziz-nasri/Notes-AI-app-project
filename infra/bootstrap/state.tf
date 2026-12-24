data "aws_caller_identity" "current" {}

data "aws_s3_bucket" "state" {
  bucket = var.state_bucket_name
}

locals {
  account_id = data.aws_caller_identity.current.account_id
}