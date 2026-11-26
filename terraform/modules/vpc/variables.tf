variable "name" {
  description = "VPC name, e.g. bimobond-test. Subnet names are prefixed with this."
  type        = string
}

variable "cidr_block" {
  description = "Primary CIDR of the VPC."
  type        = string

  validation {
    condition     = can(cidrhost(var.cidr_block, 0))
    error_message = "cidr_block must be a valid IPv4 CIDR."
  }
}

variable "subnets" {
  description = "Subnets keyed by logical name (e.g. app-a). tier is one of public, app, data, ops."
  type = map(object({
    cidr_block        = string
    availability_zone = string
    tier              = string
  }))

  validation {
    condition     = alltrue([for s in values(var.subnets) : contains(["public", "app", "data", "ops"], s.tier)])
    error_message = "Each subnet tier must be one of: public, app, data, ops."
  }
}

variable "tags" {
  description = "Tags applied to the VPC and subnets (FinOps: env, layer, owner, managed_by, cost_center)."
  type        = map(string)
  default     = {}
}
