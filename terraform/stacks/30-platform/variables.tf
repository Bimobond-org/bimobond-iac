variable "region" {
  description = "Tencent Cloud region."
  type        = string
}

variable "env" {
  description = "Environment name (test, staging, prod)."
  type        = string
}

variable "cost_center" {
  description = "FinOps cost center tag."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID from 10-foundation."
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR (SSL VPN local_address)."
  type        = string
}

variable "default_route_table_id" {
  description = "VPC default route table ID (NAT default route)."
  type        = string
}

variable "subnet_ids" {
  description = "Subnet IDs from 10-foundation (needs ops-a)."
  type        = map(string)
}

variable "security_group_ids" {
  description = "SG IDs from 10-foundation (needs ops)."
  type        = map(string)
}

variable "vpn_client_cidr" {
  description = "SSL VPN client pool (remote_address)."
  type        = string
}

variable "nat_bandwidth" {
  description = "Traditional NAT max bandwidth Mbps (20/50/100/…)."
  type        = number
  default     = 100
}

variable "vpn_bandwidth" {
  description = "SSL VPN gateway bandwidth Mbps (5/10/20/…)."
  type        = number
  default     = 5
}

variable "vpn_max_connection" {
  description = "SSL VPN max concurrent clients (5/10/20/50/100)."
  type        = number
  default     = 5
}

variable "bastion_cpu" {
  description = "Bastion CVM CPU cores (Desktop needs >= 2)."
  type        = number
  default     = 2
}

variable "bastion_memory" {
  description = "Bastion CVM memory GB."
  type        = number
  default     = 4
}

variable "enable_vpn_bastion" {
  description = "Create SSL VPN + Ubuntu Desktop bastion (slice 2). Set true after NAT is applied."
  type        = bool
  default     = true
}

variable "bastion_pem_path" {
  description = "Where to write the bastion SSH private key (absolute path under the live leaf)."
  type        = string
  default     = ""
}

variable "enable_clb_edgeone" {
  description = "Create dual CLB + EdgeOne zone/acceleration domains. False for prod until Defender-capable plan exists."
  type        = bool
  default     = false
}

variable "edgeone_plan_id" {
  description = "EdgeOne prepaid plan ID (e.g. edgeone-…)."
  type        = string
  default     = ""
}

variable "edgeone_zone_name" {
  description = "EdgeOne site/zone (apex, e.g. bimobond.com). Apps use web|socket|api.<env>.<zone>."
  type        = string
  default     = ""
}

variable "edgeone_area" {
  description = "EdgeOne acceleration area: overseas | mainland | global."
  type        = string
  default     = "overseas"
}

variable "admin_cidrs" {
  description = "Break-glass admin CIDRs for TKE public API (443)."
  type        = list(string)
  default     = []
}

variable "enable_tke" {
  description = "Create managed TKE + serverless/super node pool + API endpoints."
  type        = bool
  default     = false
}

variable "tke_cluster_version" {
  description = "Kubernetes version for managed TKE."
  type        = string
  default     = "1.34.1"
}

variable "tke_service_cidr" {
  description = "Cluster Service CIDR (must not overlap VPC; mask 17-27; host count must match cluster_max_service_num). VPC-CNI only."
  type        = string
  default     = "172.16.0.0/24"
}

variable "tke_cluster_level" {
  description = "TKE managed cluster tier (L5/L20/…)."
  type        = string
  default     = "L5"
}

variable "enable_api_gateway" {
  description = "Create Cloud Native API Gateway (rest-api hop). Requires public CLB."
  type        = bool
  default     = false
}

variable "api_gateway_version" {
  description = "Kong gateway engine version (e.g. 2.5.1)."
  type        = string
  default     = "2.5.1"
}

variable "api_gateway_feature_version" {
  description = "CNAG product tier: TRIAL | STANDARD | PROFESSIONAL."
  type        = string
  default     = "TRIAL"
}

variable "api_gateway_node_count" {
  description = "CNAG node count (min 2)."
  type        = number
  default     = 2
}

variable "api_gateway_node_spec" {
  description = "CNAG node spec: 1c2g | 2c4g | 4c8g | 8c16g."
  type        = string
  default     = "1c2g"
}
