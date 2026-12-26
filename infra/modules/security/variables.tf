variable "name" {
  type        = string
  description = "Name prefix, including the environment"
}

variable "environment" {
  type        = string
  description = "Environment name, used in parameter and log group paths"
}

variable "vpc_id" {
  type        = string
  description = "VPC ID"
}

variable "endpoint_security_group_id" {
  type        = string
  description = "Security group of the interface endpoints"
}

variable "s3_prefix_list_id" {
  type        = string
  description = "S3 gateway endpoint prefix list"
}

variable "permissions_boundary_arn" {
  type        = string
  description = "Boundary required on every workload role"
}

variable "app_port" {
  type        = number
  description = "Port the app listens on"
  default     = 8080
}

variable "db_port" {
  type        = number
  description = "PostgreSQL port"
  default     = 5432
}

variable "db_secret_arn" {
  type        = string
  description = "ARN of the RDS master secret, once the data module exists"
  default     = null
}

variable "bedrock_model_id" {
  type        = string
  description = "Foundation model ID behind the EU inference profile"
  default     = "amazon.nova-lite-v1:0"
}

variable "bedrock_regions" {
  type        = list(string)
  description = "Destination Regions of the inference profile"
  default     = ["eu-central-1", "eu-north-1", "eu-west-1", "eu-west-3"]
}

variable "artifacts_kms_key_arn" {
  type        = string
  description = "KMS key of the artifact bucket"
}