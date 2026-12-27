variable "name" {
  type        = string
  description = "Name prefix, including the environment"
}

variable "environment" {
  type        = string
  description = "Environment name, used in parameter paths"
}

variable "subnet_ids" {
  type        = list(string)
  description = "Data tier subnet IDs"
}

variable "db_security_group_id" {
  type        = string
  description = "Database security group"
}

variable "artifacts_kms_key_arn" {
  type        = string
  description = "KMS key for the artifact bucket"
}

variable "db_instance_class" {
  type        = string
  description = "RDS instance class"
  default     = "db.t4g.micro"
}

variable "publisher_arns" {
  type        = list(string)
  description = "The only IAM users or roles allowed to upload artifacts"

  validation {
    condition     = length(var.publisher_arns) > 0
    error_message = "At least one publisher is required."
  }
}