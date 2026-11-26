output "security_group_ids" {
  description = "Map of role (app, data, ops) to security group ID."
  value       = { for k, sg in tencentcloud_security_group.this : k => sg.id }
}
