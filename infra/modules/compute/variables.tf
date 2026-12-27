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
  description = "App tier subnet IDs"
}

variable "security_group_id" {
  type        = string
  description = "App security group"
}

variable "instance_profile_name" {
  type        = string
  description = "Instance profile of the app"
}

variable "artifacts_bucket" {
  type        = string
  description = "Bucket holding the app bundle"
}

variable "bundle_key" {
  type        = string
  description = "Object key of the .tar.gz bundle, which must contain bin/start.sh"
}

variable "app_port" {
  type        = number
  description = "Port the app listens on"
  default     = 8080
}

variable "ai_provider" {
  type        = string
  description = "mock until Bedrock is available"
  default     = "mock"

  validation {
    condition     = contains(["mock", "bedrock"], var.ai_provider)
    error_message = "Use mock or bedrock."
  }
}

variable "instance_type" {
  type        = string
  description = "EC2 instance type (x86_64)"
  default     = "t3.micro"
}

variable "instance_count" {
  type        = number
  description = "Number of app instances"
  default     = 2
}

variable "target_group_arns" {
  type        = list(string)
  description = "ALB target groups, once the edge module exists"
  default     = []
}