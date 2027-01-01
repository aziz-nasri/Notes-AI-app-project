variable "environment" {
  type        = string
  description = "Environment name: baseline or ephemeral"
}

variable "full_stack" {
  type        = bool
  description = "Create the billed layers: endpoints, database, ALB and app"
  default     = false
}

variable "app_bundle_key" {
  type        = string
  description = "Bundle to run. Leave null until one is uploaded."
  default     = null
}

variable "enable_bedrock" {
  type        = bool
  description = "Off until AWS account verification is resolved"
  default     = false
}

variable "enable_cloudfront" {
  type        = bool
  description = "Off until AWS account verification is resolved"
  default     = false
}

variable "extra_publisher_arns" {
  type        = list(string)
  description = "IAM users or roles that may upload artifacts besides CI"
  default     = []
}