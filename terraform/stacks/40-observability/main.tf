locals {
  tags = {
    env         = var.env
    layer       = "observability"
    owner       = "devops"
    managed_by  = "terraform"
    cost_center = var.cost_center
  }

  name_prefix = "bimobond-${var.env}"
  app_subnet  = var.subnet_ids["app-a"]
  enabled     = var.enable_observability
}

# --- Grafana admin password (sensitive output; SSM later) ---

resource "random_password" "grafana_admin" {
  count = local.enabled ? 1 : 0

  length           = 20
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
  min_lower        = 1
  min_upper        = 1
  min_numeric      = 1
  min_special      = 1
}

# --- CLS: logset + topic (short retention) ---

resource "tencentcloud_cls_logset" "this" {
  count = local.enabled ? 1 : 0

  logset_name = "${local.name_prefix}-cls"

  dynamic "tag_list" {
    for_each = local.tags
    content {
      key   = tag_list.key
      value = tag_list.value
    }
  }
}

resource "tencentcloud_cls_topic" "app" {
  count = local.enabled ? 1 : 0

  topic_name      = "${local.name_prefix}-app"
  logset_id       = tencentcloud_cls_logset.this[0].id
  partition_count = 1
  period          = var.cls_retention_days
  storage_type    = "hot"
  describes       = "BimoBond ${var.env} application logs"
  auto_split      = true

  tags = local.tags
}

# --- TMP: Managed Prometheus (VPC + app subnet) ---

resource "tencentcloud_monitor_tmp_instance" "this" {
  count = local.enabled ? 1 : 0

  instance_name       = "${local.name_prefix}-tmp"
  vpc_id              = var.vpc_id
  subnet_id           = local.app_subnet
  data_retention_time = var.tmp_retention_days
  zone                = var.availability_zone

  tags = local.tags
}

# --- TMG: Managed Grafana (VPC-only; VPN for admin UI) ---

resource "tencentcloud_monitor_grafana_instance" "this" {
  count = local.enabled ? 1 : 0

  instance_name         = "${local.name_prefix}-tmg"
  vpc_id                = var.vpc_id
  subnet_ids            = [local.app_subnet]
  grafana_init_password = random_password.grafana_admin[0].result
  enable_internet       = false
  is_destroy            = true

  tags = local.tags
}

resource "tencentcloud_monitor_tmp_manage_grafana_attachment" "this" {
  count = local.enabled ? 1 : 0

  grafana_id  = tencentcloud_monitor_grafana_instance.this[0].id
  instance_id = tencentcloud_monitor_tmp_instance.this[0].id
}

# --- APM workspace ---

resource "tencentcloud_apm_instance" "this" {
  count = local.enabled ? 1 : 0

  name                = "${local.name_prefix}-apm"
  description         = "BimoBond ${var.env} APM"
  trace_duration      = var.apm_trace_duration_days
  span_daily_counters = 0

  tags = local.tags
}

# --- RUM: taw instance + web project ---

resource "tencentcloud_rum_taw_instance" "this" {
  count = local.enabled ? 1 : 0

  area_id             = var.rum_area_id
  charge_type         = 1 # PAYG
  data_retention_days = var.rum_retention_days
  instance_name       = "${local.name_prefix}-rum"
  instance_desc       = "BimoBond ${var.env} RUM"

  tags = local.tags
}

resource "tencentcloud_rum_project" "web" {
  count = local.enabled ? 1 : 0

  name             = "${local.name_prefix}-web"
  instance_id      = tencentcloud_rum_taw_instance.this[0].id
  rate             = "100"
  enable_url_group = 0
  type             = "web"
  url              = var.rum_project_url
  desc             = "BimoBond ${var.env} web RUM"
}
