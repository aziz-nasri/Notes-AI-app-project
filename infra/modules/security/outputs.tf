output "alb_security_group_id" {
  description = "ALB security group"
  value       = aws_security_group.this["alb"].id
}

output "app_security_group_id" {
  description = "App security group"
  value       = aws_security_group.this["app"].id
}

output "db_security_group_id" {
  description = "Database security group"
  value       = aws_security_group.this["db"].id
}

output "instance_profile_name" {
  description = "Instance profile of the app"
  value       = aws_iam_instance_profile.app.name
}

output "app_role_arn" {
  description = "IAM role of the app"
  value       = aws_iam_role.app.arn
}

output "bedrock_arns" {
  description = "Bedrock resources the app may invoke"
  value       = concat([local.profile_arn], local.model_arns)
}