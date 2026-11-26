output "postgres_id" {
  description = "TencentDB PostgreSQL instance ID."
  value       = tencentcloud_postgresql_instance.this.id
}

output "postgres_private_ip" {
  description = "PostgreSQL private IP."
  value       = tencentcloud_postgresql_instance.this.private_access_ip
}

output "postgres_port" {
  description = "PostgreSQL port."
  value       = tencentcloud_postgresql_instance.this.private_access_port
}

output "redis_id" {
  description = "Redis instance ID."
  value       = tencentcloud_redis_instance.this.id
}

output "redis_ip" {
  description = "Redis private IP."
  value       = tencentcloud_redis_instance.this.ip
}

output "cos_uploads_bucket" {
  description = "COS bucket for uploads / VOD."
  value       = tencentcloud_cos_bucket.uploads.bucket
}

output "cos_argo_backup_bucket" {
  description = "COS bucket for Argo state backup (no secrets)."
  value       = tencentcloud_cos_bucket.argo_backup.bucket
}

output "kms_key_id" {
  description = "KMS key for data-layer secrets."
  value       = tencentcloud_kms_key.data.id
}

output "ssm_postgres_secret_name" {
  description = "SSM secret name holding Postgres credentials (for ESO)."
  value       = tencentcloud_ssm_secret.postgres.secret_name
}

output "ssm_redis_secret_name" {
  description = "SSM secret name holding Redis password (for ESO)."
  value       = tencentcloud_ssm_secret.redis.secret_name
}
