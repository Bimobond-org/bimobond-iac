output "vpc_id" {
  description = "VPC ID. Consumed by the 20-data and 30-platform layers."
  value       = module.vpc.vpc_id
}

output "default_route_table_id" {
  description = "Default VPC route table. 30-platform adds NAT 0.0.0.0/0 here."
  value       = module.vpc.default_route_table_id
}

output "subnet_ids" {
  description = "Subnet IDs keyed by logical name."
  value       = module.vpc.subnet_ids
}

output "subnet_cidrs_by_tier" {
  description = "Subnet CIDRs grouped by tier (public, app, data, ops)."
  value       = module.vpc.subnet_cidrs_by_tier
}

output "security_group_ids" {
  description = "Security group IDs keyed by role (app, data, ops)."
  value       = module.security_groups.security_group_ids
}
