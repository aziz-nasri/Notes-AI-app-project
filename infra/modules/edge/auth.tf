data "aws_region" "current" {}

resource "aws_cognito_user_pool" "this" {
  name                     = var.name
  username_attributes      = ["email"]
  auto_verified_attributes = ["email"]

  admin_create_user_config {
    allow_admin_create_user_only = false
  }

  password_policy {
    minimum_length    = 12
    require_lowercase = true
    require_uppercase = true
    require_numbers   = true
    require_symbols   = true
  }
}

resource "aws_cognito_user_pool_client" "web" {
  name                          = "${var.name}-web"
  user_pool_id                  = aws_cognito_user_pool.this.id
  generate_secret               = false
  prevent_user_existence_errors = "ENABLED"
  explicit_auth_flows           = ["ALLOW_USER_SRP_AUTH", "ALLOW_USER_PASSWORD_AUTH", "ALLOW_REFRESH_TOKEN_AUTH"]
}

locals {
  issuer = "https://cognito-idp.${data.aws_region.current.region}.amazonaws.com/${aws_cognito_user_pool.this.id}"
}

# Fetched by Terraform the app has no internet egress
data "http" "jwks" {
  url = "${local.issuer}/.well-known/jwks.json"

  retry {
    attempts     = 5
    min_delay_ms = 1000
    max_delay_ms = 5000
  }

  lifecycle {
    postcondition {
      condition     = self.status_code == 200
      error_message = "Could not fetch the signing keys."
    }
  }
}

resource "aws_ssm_parameter" "auth" {
  for_each = {
    "cognito/issuer"    = local.issuer
    "cognito/client_id" = aws_cognito_user_pool_client.web.id
    "cognito/jwks"      = data.http.jwks.response_body
  }

  name  = "/notes-ai/${var.environment}/${each.key}"
  type  = "String"
  value = each.value
}