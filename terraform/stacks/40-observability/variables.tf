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
  description = "Subnet IDs keyed by logical name from 10-foundation (needs app-a)."
  type        = map(string)
}

variable "enable_observability" {
  description = "When false, create no observability resources (staging/prod until go)."
  type        = bool
  default     = false
}

variable "availability_zone" {
  description = "AZ for TMP/TMG (Riyadh AZ1)."
  type        = string
  default     = "me-saudi-arabia-1"
}

variable "cls_retention_days" {
  description = "CLS topic retention in days (test: short)."
  type        = number
  default     = 7
}

variable "tmp_retention_days" {
  description = "TMP data retention. Allowed: 15, 30, 45, 90, 180, 365, 730."
  type        = number
  default     = 15
}

variable "apm_trace_duration_days" {
  description = "APM trace retention days."
  type        = number
  default     = 7
}

variable "rum_area_id" {
  description = "RUM business-system area ID (CreateTawInstance). Adjust if create fails in Riyadh."
  type        = number
  default     = 1
}

variable "rum_retention_days" {
  description = "RUM taw instance data retention days."
  type        = number
  default     = 30
}

variable "rum_project_url" {
  description = "Optional RUM project webpage URL."
  type        = string
  default     = "bimobond.com"
}
