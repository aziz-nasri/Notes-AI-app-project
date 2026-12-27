output "db_secret_arn" {
  description = "Secrets Manager ARN of the master password"
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
}

output "artifacts_bucket" {
  description = "Artifact bucket name"
  value       = aws_s3_bucket.artifacts.id
}