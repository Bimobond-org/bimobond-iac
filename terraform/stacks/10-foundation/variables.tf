variable "region" {
  description = "Tencent Cloud region. Riyadh is me-saudi-arabia, with two AZs: me-saudi-arabia-1 and -2."
  type        = string
}

variable "env" {
  description = "Environment name used in tags and resource names (test, staging, prod)."
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR for this environment. Topology is identical; only the base prefix changes."
  type        = string
}

variable "subnets" {
  description = "Subnets per tier across the two Riyadh availability zones."
  type = map(object({
    cidr_block        = string
    availability_zone = string
    tier              = string
  }))
}

variable "admin_cidrs" {
  description = "Break-glass admin CIDRs allowed SSH to the ops bastion (and later TKE API via 30-platform)."
  type        = list(string)
}

variable "vpn_client_cidr" {
  description = "SSL VPN client pool for this env (IAC: test 10.100.0.0/24, staging 10.100.1.0/24, prod 10.100.2.0/24). Gateway is created in 30-platform."
  type        = string
}

variable "app_ports" {
  description = "Ports the BimoBond pods listen on, reachable from the public (CLB) subnets."
  type        = list(number)
  default     = [80]
}

variable "cost_center" {
  description = "FinOps cost center tag."
  type        = string
}

variable "edgeone_origin_cidrs" {
  description = "EdgeOne origin-pull IPv4 CIDRs for clb-public SG (from 30-platform output edgeone_origin_ipv4_cidrs)."
  type        = list(string)
  default     = []
}
