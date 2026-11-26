variable "name_prefix" {
  description = "Prefix for security group names, e.g. bimobond-test."
  type        = string
}

variable "groups" {
  description = <<-EOT
    Security groups keyed by role (e.g. app, data). Rules use the Tencent
    lite-rule string format: ACTION#CIDR#PORT#PROTOCOL, e.g. "ACCEPT#10.30.16.0/20#3306#TCP".
  EOT
  type = map(object({
    description      = string
    ingress          = list(string)
    egress           = list(string)
    manage_lite_rule = optional(bool, true) # false = SG only; rules owned elsewhere (e.g. address templates)
  }))
}

variable "tags" {
  description = "Tags applied to security groups."
  type        = map(string)
  default     = {}
}
