variable "name" {
  type        = string
  description = "Name prefix, including the environment"
}

variable "environment" {
  type        = string
  description = "Environment name, used in parameter paths"
}

variable "vpc_id" {
  type        = string
  description = "VPC ID"
}

variable "alb_subnet_ids" {
  type        = list(string)
  description = "ALB tier subnet IDs"
}

variable "alb_security_group_id" {
  type        = string
  description = "ALB security group"
}

variable "app_security_group_id" {
  type        = string
  description = "App security group, used for the SSM tunnel"
}

variable "app_port" {
  type        = number
  description = "Port the app listens on"
  default     = 8080
}

variable "enable_cloudfront" {
  type        = bool
  description = "Off until AWS account verification is resolved"
  default     = false
}