output "alb_subnet_ids" {
  description = "Subnet IDs of the alb tier"
  value       = [for k, v in local.subnets : aws_subnet.this[k].id if v.tier == "alb"]
}

output "app_subnet_ids" {
  description = "Subnet IDs of the app tier"
  value       = [for k, v in local.subnets : aws_subnet.this[k].id if v.tier == "app"]
}

output "data_subnet_ids" {
  description = "Subnet IDs of the data tier"
  value       = [for k, v in local.subnets : aws_subnet.this[k].id if v.tier == "data"]
}

output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.this.id
}

output "endpoint_security_group_id" {
  description = "Security group of the interface endpoints"
  value       = aws_security_group.endpoints.id
}

output "s3_prefix_list_id" {
  description = "S3 prefix list, for app egress rules"
  value       = aws_vpc_endpoint.s3.prefix_list_id
}