locals {
  app_prefix = "${var.project}-app"
  app_roles  = "arn:aws:iam::${local.account_id}:role/${local.app_prefix}-*"
  profiles   = "arn:aws:iam::${local.account_id}:instance-profile/${local.app_prefix}-*"
}

# Ceiling for every workload role CI creates
data "aws_iam_policy_document" "boundary" {
  statement {
    actions = [
      "bedrock:InvokeModel",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams",
      "ssm:GetParameter",
      "ssm:UpdateInstanceInformation",
      "ssmmessages:*",
      "secretsmanager:GetSecretValue",
      "kms:Decrypt",
      "s3:GetObject",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_policy" "boundary" {
  name   = "gha-${var.project}-boundary"
  policy = data.aws_iam_policy_document.boundary.json
}


resource "aws_iam_role_policy_attachment" "plan_readonly" {
  role       = aws_iam_role.plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

data "aws_iam_policy_document" "plan_state" {
  statement {
    actions   = ["s3:ListBucket"]
    resources = [data.aws_s3_bucket.state.arn]
  }
  statement {
    actions = ["s3:GetObject"]
    resources = [
      "${data.aws_s3_bucket.state.arn}/baseline/*",
      "${data.aws_s3_bucket.state.arn}/ephemeral/*",
    ]
  }
  statement {
    actions = ["s3:PutObject", "s3:DeleteObject"]
    resources = [
      "${data.aws_s3_bucket.state.arn}/baseline/*.tflock",
      "${data.aws_s3_bucket.state.arn}/ephemeral/*.tflock",
    ]
  }
}

resource "aws_iam_role_policy" "plan_state" {
  name   = "state"
  role   = aws_iam_role.plan.id
  policy = data.aws_iam_policy_document.plan_state.json
}


data "aws_iam_policy_document" "apply" {
  statement {
    sid = "RegionalServices"
    actions = [
      "ec2:*", "elasticloadbalancing:*", "autoscaling:*", "rds:*",
      "logs:*", "cloudwatch:*", "ssm:*", "secretsmanager:*", "kms:*", "cognito-idp:*",
    ]
    resources = ["*"]

    condition {
      test     = "StringEquals"
      variable = "aws:RequestedRegion"
      values   = [var.region]
    }
  }

  statement {
    sid       = "ProtectLogsKey"
    effect    = "Deny"
    actions   = ["kms:Put*", "kms:Update*", "kms:Disable*", "kms:DeleteAlias", "kms:ScheduleKeyDeletion", "kms:CreateGrant", "kms:TagResource", "kms:UntagResource", "kms:Decrypt"]
    resources = [aws_kms_key.logs.arn]
  }

  statement {
    sid       = "ProtectArtifactsKey"
    effect    = "Deny"
    actions   = ["kms:Put*", "kms:Update*", "kms:Disable*", "kms:DeleteAlias", "kms:ScheduleKeyDeletion", "kms:CreateGrant", "kms:TagResource", "kms:UntagResource"]
    resources = [aws_kms_key.artifacts.arn]
  }

  statement {
    sid       = "CloudFrontIsGlobal"
    actions   = ["cloudfront:*"]
    resources = ["*"]
  }

  statement {
    sid     = "AppBuckets"
    actions = ["s3:*"]
    resources = [
      "arn:aws:s3:::${local.app_prefix}-*",
      "arn:aws:s3:::${local.app_prefix}-*/*",
    ]
  }

  statement {
    sid       = "ListState"
    actions   = ["s3:ListBucket"]
    resources = [data.aws_s3_bucket.state.arn]
  }

  statement {
    sid       = "EphemeralState"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["${data.aws_s3_bucket.state.arn}/ephemeral/*"]
  }

  statement {
    sid       = "ReadIam"
    actions   = ["iam:Get*", "iam:List*"]
    resources = ["*"]
  }

  statement {
    sid       = "WriteRolesOnlyWithBoundary"
    actions   = ["iam:CreateRole", "iam:PutRolePolicy", "iam:AttachRolePolicy", "iam:DetachRolePolicy", "iam:DeleteRolePolicy"]
    resources = [local.app_roles]

    condition {
      test     = "StringEquals"
      variable = "iam:PermissionsBoundary"
      values   = [aws_iam_policy.boundary.arn]
    }
  }

  statement {
    sid = "ManageAppRolesAndProfiles"
    actions = [
      "iam:DeleteRole", "iam:TagRole", "iam:UntagRole", "iam:UpdateAssumeRolePolicy",
      "iam:CreateInstanceProfile", "iam:DeleteInstanceProfile", "iam:TagInstanceProfile",
      "iam:AddRoleToInstanceProfile", "iam:RemoveRoleFromInstanceProfile",
    ]
    resources = [local.app_roles, local.profiles]
  }

  statement {
    sid       = "PassAppRoleToEc2"
    actions   = ["iam:PassRole"]
    resources = [local.app_roles]

    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["ec2.amazonaws.com"]
    }
  }

  statement {
    sid       = "ServiceLinkedRoles"
    actions   = ["iam:CreateServiceLinkedRole"]
    resources = ["arn:aws:iam::${local.account_id}:role/aws-service-role/*"]
  }
}

resource "aws_iam_policy" "apply" {
  name   = "gha-${var.project}-apply"
  policy = data.aws_iam_policy_document.apply.json
}

resource "aws_iam_role_policy_attachment" "apply" {
  role       = aws_iam_role.apply.name
  policy_arn = aws_iam_policy.apply.arn
}