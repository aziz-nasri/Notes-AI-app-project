resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

locals {
  trust_subjects = {
    plan = [
      "${var.github_subject_prefix}:pull_request",
      "${var.github_subject_prefix}:ref:refs/heads/main",
    ]
    apply = ["${var.github_subject_prefix}:environment:ephemeral"]
  }
}

data "aws_iam_policy_document" "trust" {
  for_each = local.trust_subjects

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = each.value
    }
  }
}


resource "aws_iam_role" "plan" {
  name               = "gha-${var.project}-plan"
  assume_role_policy = data.aws_iam_policy_document.trust["plan"].json
}

resource "aws_iam_role" "apply" {
  name               = "gha-${var.project}-apply-ephemeral"
  assume_role_policy = data.aws_iam_policy_document.trust["apply"].json
}