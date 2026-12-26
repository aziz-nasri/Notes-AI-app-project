variable "name" {
  type        = string
  description = "Name prefix, including the environment"
}

variable "vpc_cidr" {
  type        = string
  description = "CIDR block of the VPC"
  default     = "10.0.0.0/16"
}

variable "enable_interface_endpoints" {
  type        = bool
  description = "Create the billed interface endpoints"
  default     = false
}

variable "flow_log_bucket_arn" {
  type        = string
  description = "Bucket that receives VPC flow logs"
}