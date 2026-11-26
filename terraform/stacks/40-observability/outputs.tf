output "cls_logset_id" {
  description = "CLS logset ID (null if observability disabled)."
  value       = try(tencentcloud_cls_logset.this[0].id, null)
}

output "cls_topic_id" {
  description = "CLS app topic ID."
  value       = try(tencentcloud_cls_topic.app[0].id, null)
}

output "tmp_instance_id" {
  description = "TMP (Managed Prometheus) instance ID."
  value       = try(tencentcloud_monitor_tmp_instance.this[0].id, null)
}

output "tmp_api_root_path" {
  description = "Prometheus HTTP API root."
  value       = try(tencentcloud_monitor_tmp_instance.this[0].api_root_path, null)
}

output "tmp_ipv4_address" {
  description = "TMP private IPv4."
  value       = try(tencentcloud_monitor_tmp_instance.this[0].ipv4_address, null)
}

output "grafana_instance_id" {
  description = "TMG (Managed Grafana) instance ID."
  value       = try(tencentcloud_monitor_grafana_instance.this[0].id, null)
}

output "grafana_internal_url" {
  description = "Grafana VPC/internal URL (use over VPN)."
  value       = try(tencentcloud_monitor_grafana_instance.this[0].internal_url, null)
}

output "grafana_root_url" {
  description = "Grafana root URL."
  value       = try(tencentcloud_monitor_grafana_instance.this[0].root_url, null)
}

output "grafana_admin_password" {
  description = "Grafana admin password (sensitive)."
  value       = try(random_password.grafana_admin[0].result, null)
  sensitive   = true
}

output "apm_instance_id" {
  description = "APM workspace ID."
  value       = try(tencentcloud_apm_instance.this[0].instance_id, null)
}

output "apm_token" {
  description = "APM reporting token (sensitive)."
  value       = try(tencentcloud_apm_instance.this[0].token, null)
  sensitive   = true
}

output "rum_taw_instance_id" {
  description = "RUM business-system (taw) instance ID."
  value       = try(tencentcloud_rum_taw_instance.this[0].id, null)
}

output "rum_project_id" {
  description = "RUM web project ID."
  value       = try(tencentcloud_rum_project.web[0].id, null)
}

output "rum_project_key" {
  description = "RUM project key for SDK."
  value       = try(tencentcloud_rum_project.web[0].key, null)
}
