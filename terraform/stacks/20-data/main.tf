locals {
  tags = {
    env         = var.env
    layer       = "data"
    owner       = "devops"
    managed_by  = "terraform"
    cost_center = var.cost_center
  }

  name_prefix = "bimobond-${var.env}"

  data_subnet_id = var.subnet_ids["data-a"]
  data_sg_id     = var.security_group_ids["data"]

  # Riyadh Redis: single-AZ is whitelist-only → multi-AZ.
  # Zone numeric IDs: AZ1 confirmed 101001 (RIYADH-NOTES); AZ2 101002 from region pairing — confirm in console if create fails.
  # availability_zones_by_product data source is UnsupportedRegion in me-saudi-arabia.
  redis_replicas = max(var.redis.redis_replicas_num, 1)
  redis_zone_id_az2 = 101002 # me-saudi-arabia-2
  redis_replica_zone_ids = [
    for _ in range(local.redis_replicas) : local.redis_zone_id_az2
  ]
}

# --- Secrets (state-local for now; SSM versions for ESO later) ---

resource "random_password" "postgres" {
  length           = 24
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
  min_lower        = 1
  min_upper        = 1
  min_numeric      = 1
  min_special      = 1
}

resource "random_password" "redis" {
  length           = 16
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
  min_lower        = 1
  min_upper        = 1
  min_numeric      = 1
  min_special      = 1
}

resource "tencentcloud_kms_key" "data" {
  alias               = "${local.name_prefix}-data"
  description         = "BimoBond ${var.env} data-layer key (SSM / disk)"
  is_enabled          = true
  key_rotation_enabled = true
  pending_delete_window_in_days = 7
  tags                = local.tags
}

resource "tencentcloud_ssm_secret" "postgres" {
  secret_name = "${local.name_prefix}-postgres-root"
  description = "PostgreSQL root password (${var.env})"
  kms_key_id  = tencentcloud_kms_key.data.id
  tags        = local.tags
}

resource "tencentcloud_ssm_secret_version" "postgres" {
  secret_name = tencentcloud_ssm_secret.postgres.secret_name
  version_id  = "v1"
  secret_string = jsonencode({
    username = "root123"
    password = random_password.postgres.result
  })
}

resource "tencentcloud_ssm_secret" "redis" {
  secret_name = "${local.name_prefix}-redis"
  description = "Redis password (${var.env})"
  kms_key_id  = tencentcloud_kms_key.data.id
  tags        = local.tags
}

resource "tencentcloud_ssm_secret_version" "redis" {
  secret_name = tencentcloud_ssm_secret.redis.secret_name
  version_id  = "v1"
  secret_string = jsonencode({
    password = random_password.redis.result
  })
}

# --- PostgreSQL HA PAYG (Riyadh: HA-only) ---

resource "tencentcloud_postgresql_instance" "this" {
  name              = "${local.name_prefix}-pg"
  availability_zone = "me-saudi-arabia-1"
  charge_type       = "POSTPAID_BY_HOUR"
  vpc_id            = var.vpc_id
  subnet_id         = local.data_subnet_id
  security_groups = [local.data_sg_id]

  db_major_version = var.postgres.db_major_version
  root_user        = "root123"
  root_password    = random_password.postgres.result
  charset          = "UTF8"

  cpu     = var.postgres.cpu
  memory  = var.postgres.memory
  storage = var.postgres.storage

  db_node_set {
    role = "Primary"
    zone = "me-saudi-arabia-1"
  }

  db_node_set {
    zone = "me-saudi-arabia-2"
  }

  tags = local.tags

  timeouts {
    create = "90m"
    update = "90m"
  }
}

# --- Redis multi-AZ (Riyadh blocks single-AZ unless whitelisted) ---

resource "tencentcloud_redis_instance" "this" {
  name               = "${local.name_prefix}-redis"
  availability_zone  = "me-saudi-arabia-1"
  type_id            = var.redis.type_id
  charge_type        = "POSTPAID"
  mem_size           = var.redis.mem_size
  redis_replicas_num = local.redis_replicas
  replica_zone_ids   = local.redis_replica_zone_ids
  port               = 6379
  password           = random_password.redis.result
  vpc_id             = var.vpc_id
  subnet_id          = local.data_subnet_id
  security_groups    = [local.data_sg_id]
  force_delete       = true
  tags               = local.tags
}

# --- COS: uploads/VOD + Argo backup (Single-AZ; Riyadh Multi-AZ package unavailable) ---

data "tencentcloud_user_info" "me" {}

resource "random_id" "cos" {
  byte_length = 4
}

resource "tencentcloud_cos_bucket" "uploads" {
  # COS requires BucketName-APPID
  bucket = "${local.name_prefix}-uploads-${random_id.cos.hex}-${data.tencentcloud_user_info.me.app_id}"
  acl    = "private"

  dynamic "lifecycle_rules" {
    for_each = var.cos_uploads_expire_days > 0 ? [1] : []
    content {
      filter_prefix = ""
      expiration {
        days = var.cos_uploads_expire_days
      }
    }
  }

  tags = merge(local.tags, { purpose = "uploads-vod" })
}

resource "tencentcloud_cos_bucket" "argo_backup" {
  bucket = "${local.name_prefix}-argo-backup-${random_id.cos.hex}-${data.tencentcloud_user_info.me.app_id}"
  acl    = "private"
  tags   = merge(local.tags, { purpose = "argo-backup" })
}
