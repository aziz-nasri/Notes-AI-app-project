variable "name" {
  type        = string
  description = "Name prefix, including the environment"
}

variable "vpc_id" {
  type        = string
  description = "VPC ID"
}

variable "subnet_ids" {
  type        = list(string)
  description = "App tier subnet IDs"
}

variable "security_group_id" {
  type        = string
  description = "Security group of the interface endpoints"
}

variable "app_role_arn" {
  type        = string
  description = "Only this role may use the endpoint"
}

variable "model_arns" {
  type        = list(string)
  description = "Inference profile and foundation model ARNs the app may invoke"
}