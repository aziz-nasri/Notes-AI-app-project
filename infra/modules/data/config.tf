# Non-secret connection settings, password in Secrets Manager
resource "aws_ssm_parameter" "this" {
  for_each = {
    "db/host"       = aws_db_instance.this.address
    "db/name"       = aws_db_instance.this.db_name
    "db/secret_arn" = aws_db_instance.this.master_user_secret[0].secret_arn
  }

  name  = "/notes-ai/${var.environment}/${each.key}"
  type  = "String"
  value = each.value
}