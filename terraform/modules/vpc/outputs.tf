output "vpc_id" {
  description = "ID of the VPC."
  value       = tencentcloud_vpc.this.id
}

output "vpc_cidr_block" {
  description = "Primary CIDR of the VPC."
  value       = tencentcloud_vpc.this.cidr_block
}

output "default_route_table_id" {
  description = "Default route table ID (used by 30-platform for NAT default route)."
  value       = tencentcloud_vpc.this.default_route_table_id
}

output "subnet_ids" {
  description = "Map of logical subnet name to subnet ID."
  value       = { for k, s in tencentcloud_subnet.this : k => s.id }
}

output "subnet_cidrs_by_tier" {
  description = "Map of tier (public, app, data, ops) to the list of subnet CIDRs in that tier."
  value = {
    for tier in ["public", "app", "data", "ops"] :
    tier => [for k, s in var.subnets : s.cidr_block if s.tier == tier]
  }
}
