output "target_group_arn" {
  description = "App target group"
  value       = aws_lb_target_group.app.arn
}

output "alb_dns_name" {
  description = "Internal ALB DNS name"
  value       = aws_lb.this.dns_name
}

output "cloudfront_domain" {
  description = "Distribution domain, null while disabled"
  value       = one(aws_cloudfront_distribution.this[*].domain_name)
}

output "static_bucket" {
  description = "Static content bucket"
  value       = aws_s3_bucket.static.id
}

output "user_pool_id" {
  description = "Cognito user pool"
  value       = aws_cognito_user_pool.this.id
}

output "user_pool_client_id" {
  description = "Cognito web client"
  value       = aws_cognito_user_pool_client.web.id
}