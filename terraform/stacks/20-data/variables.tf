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

variable "subnet_ids" {
  description = "Subnet IDs keyed by logical name from 10-foundation."
  type        = map(string)
}

variable "security_group_ids" {
  description = "SG IDs keyed by role from 10-foundation (needs data)."
  type        = map(string)
}

variable "postgres" {
  description = "TencentDB PostgreSQL sizing (Riyadh: HA PAYG only)."
  type = object({
    cpu              = number
    memory           = number # GB
    storage          = number # GB
    db_major_version = string
  })
}

variable "redis" {
  description = "TencentDB Redis sizing. type_id 17 = Redis 7.0 standard. Riyadh requires multi-AZ (replicas >= 1 + replica_zone_ids)."
  type = object({
    type_id            = number
    mem_size           = number # MB
    redis_replicas_num = number
  })
}

variable "cos_uploads_expire_days" {
  description = "Lifecycle expire days for uploads/VOD bucket (test 7, staging 14; prod 0 = no expire rule)."
  type        = number
}
