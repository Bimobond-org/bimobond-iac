locals {
  tags = {
    env         = var.env
    layer       = "platform"
    owner       = "devops"
    managed_by  = "terraform"
    cost_center = var.cost_center
  }

  name_prefix = "bimobond-${var.env}"

  ops_subnet_id = var.subnet_ids["ops-a"]
  ops_sg_id     = var.security_group_ids["ops"]

  clb_public_sg_id    = try(var.security_group_ids["clb-public"], null)
  clb_internal_sg_id  = try(var.security_group_ids["clb-internal"], null)
  app_subnet_id       = try(var.subnet_ids["app-a"], null)
  # Apex EdgeOne zone; env-prefixed apps: web.test.bimobond.com, etc.
  edgeone_web_host    = var.edgeone_zone_name != "" ? "web.${var.env}.${var.edgeone_zone_name}" : ""
  edgeone_socket_host = var.edgeone_zone_name != "" ? "socket.${var.env}.${var.edgeone_zone_name}" : ""
  edgeone_api_host    = var.edgeone_zone_name != "" ? "api.${var.env}.${var.edgeone_zone_name}" : ""

  # Dynamic VIP CLB has empty clb_vips; EdgeOne origin is the CLB domain hostname.
  clb_public_origin = try(tencentcloud_clb_instance.public[0].domain, null)

  # Populated after teo_origin_acl + data source (see below).
  edgeone_origin_ipv4 = try(
    data.tencentcloud_teo_origin_acl.this[0].origin_acl_info[0].current_origin_acl[0].entire_addresses[0].ipv4,
    [],
  )
}

# --- NAT + EIP (all envs — GHCR + SaaS egress) ---

resource "tencentcloud_eip" "nat" {
  name = "${local.name_prefix}-nat"
  tags = local.tags
}

resource "tencentcloud_nat_gateway" "this" {
  name                = "${local.name_prefix}-nat"
  vpc_id              = var.vpc_id
  nat_product_version = 1 # traditional
  bandwidth           = var.nat_bandwidth
  max_concurrent      = 1000000
  assigned_eip_set    = [tencentcloud_eip.nat.public_ip]
  tags                = local.tags
}

resource "tencentcloud_route_table_entry" "default_nat" {
  route_table_id         = var.default_route_table_id
  destination_cidr_block = "0.0.0.0/0"
  next_type              = "NAT"
  next_hub               = tencentcloud_nat_gateway.this.id
  # Match live API text — Tencent strips "+" to spaces; avoid ForceNew churn.
  description = "Default egress via NAT (GHCR   SaaS)"

  lifecycle {
    ignore_changes = [description]
  }
}

# --- SSL VPN (admin path) ---

resource "tencentcloud_vpn_gateway" "ssl" {
  count = var.enable_vpn_bastion ? 1 : 0

  name           = "${local.name_prefix}-sslvpn"
  vpc_id         = var.vpc_id
  bandwidth      = var.vpn_bandwidth
  zone           = "me-saudi-arabia-1"
  type           = "SSL"
  charge_type    = "POSTPAID_BY_HOUR"
  max_connection = var.vpn_max_connection
  tags           = local.tags
}

# VPC → SSL VPN clients (required return path; without this TCP from VPN times out)
resource "tencentcloud_route_table_entry" "vpn_clients" {
  count = var.enable_vpn_bastion ? 1 : 0

  route_table_id         = var.default_route_table_id
  destination_cidr_block = var.vpn_client_cidr
  next_type              = "VPN"
  next_hub               = tencentcloud_vpn_gateway.ssl[0].id
  description            = "SSL VPN client pool return path"
}

resource "tencentcloud_vpn_ssl_server" "this" {
  count = var.enable_vpn_bastion ? 1 : 0

  vpn_gateway_id      = tencentcloud_vpn_gateway.ssl[0].id
  ssl_vpn_server_name = "${local.name_prefix}-sslvpn-server"
  remote_address      = var.vpn_client_cidr
  local_address       = [var.vpc_cidr]
  ssl_vpn_protocol    = "UDP"
  ssl_vpn_port        = 1194
}

resource "tencentcloud_vpn_ssl_client" "admin" {
  count = var.enable_vpn_bastion ? 1 : 0

  ssl_vpn_server_id   = tencentcloud_vpn_ssl_server.this[0].id
  ssl_vpn_client_name = "${local.name_prefix}-admin"
}

# --- Ubuntu Desktop bastion (RDP + browser → internal dashboard) ---

data "tencentcloud_images" "ubuntu" {
  count = var.enable_vpn_bastion ? 1 : 0

  image_type       = ["PUBLIC_IMAGE"]
  image_name_regex = "^Ubuntu Server 22.04 LTS"
}

data "tencentcloud_instance_types" "bastion" {
  count = var.enable_vpn_bastion ? 1 : 0

  filter {
    name   = "instance-family"
    values = ["SA5", "S5", "SA2", "S2"]
  }

  cpu_core_count   = var.bastion_cpu
  memory_size      = var.bastion_memory
  exclude_sold_out = true
}

resource "random_password" "bastion_desktop" {
  count = var.enable_vpn_bastion ? 1 : 0

  length           = 16
  special          = true
  override_special = "!@#%^&*()-_=+"
  min_lower        = 1
  min_upper        = 1
  min_numeric      = 1
  min_special      = 1
}

resource "tls_private_key" "bastion" {
  count = var.enable_vpn_bastion ? 1 : 0

  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "tencentcloud_key_pair" "bastion" {
  count = var.enable_vpn_bastion ? 1 : 0

  key_name   = "${replace(local.name_prefix, "-", "_")}_bastion"
  public_key = tls_private_key.bastion[0].public_key_openssh
}

resource "local_sensitive_file" "bastion_pem" {
  count = var.enable_vpn_bastion && var.bastion_pem_path != "" ? 1 : 0

  content         = tls_private_key.bastion[0].private_key_pem
  filename        = var.bastion_pem_path
  file_permission = "0600"
}

resource "tencentcloud_instance" "bastion" {
  count = var.enable_vpn_bastion ? 1 : 0

  instance_name              = "${local.name_prefix}-bastion"
  availability_zone          = "me-saudi-arabia-1"
  image_id                   = data.tencentcloud_images.ubuntu[0].images[0].image_id
  instance_type              = data.tencentcloud_instance_types.bastion[0].instance_types[0].instance_type
  system_disk_type           = "CLOUD_BSSD"
  system_disk_size           = 80
  vpc_id                     = var.vpc_id
  subnet_id                  = local.ops_subnet_id
  orderly_security_groups    = [local.ops_sg_id]
  key_ids                    = [tencentcloud_key_pair.bastion[0].id]
  allocate_public_ip         = false
  internet_max_bandwidth_out = 0
  instance_charge_type       = "POSTPAID_BY_HOUR"
  hostname                   = "bastion"

  # Ubuntu Server → Desktop + xrdp + Firefox (first boot; can take 10–20+ min)
  # user_data_raw = plain text; user_data must be base64 (Tencent InvalidUserDataFormat)
  user_data_raw = <<-EOF
    #cloud-config
    package_update: true
    package_upgrade: true
    packages:
      - ubuntu-desktop-minimal
      - xrdp
      - firefox
    chpasswd:
      list: |
        ubuntu:${random_password.bastion_desktop[0].result}
      expire: false
    runcmd:
      - systemctl enable xrdp
      - systemctl restart xrdp
      - adduser xrdp ssl-cert || true
  EOF

  tags = merge(local.tags, { role = "bastion-desktop" })

  timeouts {
    create = "30m"
  }
}

# --- Dual CLB + EdgeOne (test: Personal plan; prod Defender deferred) ---

resource "tencentcloud_clb_instance" "public" {
  count = var.enable_clb_edgeone ? 1 : 0

  network_type = "OPEN"
  clb_name     = "${local.name_prefix}-public"
  vpc_id       = var.vpc_id
  # Unbound for test: gaz origin CIDR set (~312) exceeds CLB SG policy quota
  # (ClbPolicyExceedLimit). Rely on EdgeOne origin ACL + Dynamic VIP; re-bind
  # clb-public SG when quota raised or a slim plat-* family is available.
  security_groups = []
  tags            = merge(local.tags, { role = "clb-public" })
}

resource "tencentcloud_clb_instance" "internal" {
  count = var.enable_clb_edgeone ? 1 : 0

  network_type    = "INTERNAL"
  clb_name        = "${local.name_prefix}-internal"
  vpc_id          = var.vpc_id
  subnet_id       = local.app_subnet_id
  security_groups = [local.clb_internal_sg_id]
  tags            = merge(local.tags, { role = "clb-internal" })
}

resource "tencentcloud_clb_listener" "public_http" {
  count = var.enable_clb_edgeone ? 1 : 0

  clb_id        = tencentcloud_clb_instance.public[0].id
  listener_name = "${local.name_prefix}-public-http"
  protocol      = "HTTP"
  port          = 80
}

resource "tencentcloud_clb_listener" "internal_http" {
  count = var.enable_clb_edgeone ? 1 : 0

  clb_id        = tencentcloud_clb_instance.internal[0].id
  listener_name = "${local.name_prefix}-internal-http"
  protocol      = "HTTP"
  port          = 80
}

resource "tencentcloud_teo_zone" "this" {
  count = var.enable_clb_edgeone ? 1 : 0

  zone_name = var.edgeone_zone_name
  plan_id   = var.edgeone_plan_id
  type      = "partial"
  area      = var.edgeone_area
  paused    = false
  tags      = local.tags
}

resource "tencentcloud_teo_acceleration_domain" "web" {
  count = var.enable_clb_edgeone ? 1 : 0

  zone_id     = tencentcloud_teo_zone.this[0].id
  domain_name = local.edgeone_web_host

  origin_info {
    origin      = local.clb_public_origin
    origin_type = "IP_DOMAIN"
  }

  depends_on = [tencentcloud_clb_listener.public_http]
}

resource "tencentcloud_teo_acceleration_domain" "socket" {
  count = var.enable_clb_edgeone ? 1 : 0

  zone_id     = tencentcloud_teo_zone.this[0].id
  domain_name = local.edgeone_socket_host

  origin_info {
    origin      = local.clb_public_origin
    origin_type = "IP_DOMAIN"
  }

  depends_on = [tencentcloud_clb_listener.public_http]
}

resource "tencentcloud_teo_acceleration_domain" "api" {
  count = var.enable_clb_edgeone ? 1 : 0

  zone_id     = tencentcloud_teo_zone.this[0].id
  domain_name = local.edgeone_api_host

  origin_info {
    origin      = local.clb_public_origin
    origin_type = "IP_DOMAIN"
  }

  depends_on = [tencentcloud_clb_listener.public_http]
}

resource "tencentcloud_teo_origin_acl" "this" {
  count = var.enable_clb_edgeone ? 1 : 0

  zone_id           = tencentcloud_teo_zone.this[0].id
  origin_acl_family = "gaz" # console Active: Global standard (gaz-0.0.4-…)
  l7_hosts = [
    local.edgeone_web_host,
    local.edgeone_socket_host,
    local.edgeone_api_host,
  ]

  depends_on = [
    tencentcloud_teo_acceleration_domain.web,
    tencentcloud_teo_acceleration_domain.socket,
    tencentcloud_teo_acceleration_domain.api,
  ]

  timeouts {
    create = "30m"
    update = "30m"
    delete = "30m"
  }
}

data "tencentcloud_teo_origin_acl" "this" {
  count      = var.enable_clb_edgeone ? 1 : 0
  zone_id    = tencentcloud_teo_zone.this[0].id
  depends_on = [tencentcloud_teo_origin_acl.this]
}

# --- EdgeOne origin IPv4 templates (gaz; ready for SG bind when CLB policy quota allows) ---

locals {
  eo_origin_chunk_files = var.enable_clb_edgeone ? fileset("${path.module}/files/edgeone_origin_ipv4", "chunk_*.txt") : toset([])
  eo_origin_chunks = {
    for f in local.eo_origin_chunk_files :
    trimsuffix(f, ".txt") => compact([
      for line in split("\n", file("${path.module}/files/edgeone_origin_ipv4/${f}")) : trimspace(line)
    ])
  }
}

resource "tencentcloud_address_template" "edgeone_origin" {
  for_each = local.eo_origin_chunks

  name      = "${local.name_prefix}-eo-${each.key}"
  addresses = each.value
}

resource "tencentcloud_address_template_group" "edgeone_origin" {
  count = var.enable_clb_edgeone ? 1 : 0

  name         = "${local.name_prefix}-eo-origin"
  template_ids = [for t in tencentcloud_address_template.edgeone_origin : t.id]
}

# --- TKE managed + serverless/super nodes (empty cluster → pool → endpoint) ---

locals {
  app_sg_id       = try(var.security_group_ids["app"], null)
  tke_eni_subnets = var.enable_tke ? [var.subnet_ids["app-a"], var.subnet_ids["app-b"]] : []
}

resource "tencentcloud_kubernetes_cluster" "this" {
  count = var.enable_tke ? 1 : 0

  cluster_name                    = "${local.name_prefix}-tke"
  cluster_desc                    = "BimoBond ${var.env} managed TKE (VPC-CNI)"
  cluster_version                 = var.tke_cluster_version
  cluster_deploy_type             = "MANAGED_CLUSTER"
  cluster_level                   = var.tke_cluster_level
  vpc_id                          = var.vpc_id
  network_type                    = "VPC-CNI"
  eni_subnet_ids                  = local.tke_eni_subnets
  service_cidr                    = var.tke_service_cidr
  cluster_max_pod_num             = 64
  cluster_max_service_num         = 256
  deletion_protection             = false
  # Endpoints opened via tencentcloud_kubernetes_cluster_endpoint after nodes exist.
  cluster_internet = false
  cluster_intranet = false

  tags = local.tags
}

resource "tencentcloud_kubernetes_serverless_node_pool" "super" {
  count = var.enable_tke ? 1 : 0

  cluster_id = tencentcloud_kubernetes_cluster.this[0].id
  name       = "${local.name_prefix}-super"

  serverless_nodes {
    display_name = "${local.name_prefix}-super-a"
    subnet_id    = var.subnet_ids["app-a"]
  }

  serverless_nodes {
    display_name = "${local.name_prefix}-super-b"
    subnet_id    = var.subnet_ids["app-b"]
  }

  security_group_ids = [local.app_sg_id]

  labels = {
    env  = var.env
    pool = "super"
  }
}

resource "tencentcloud_kubernetes_cluster_endpoint" "this" {
  count = var.enable_tke ? 1 : 0

  cluster_id                 = tencentcloud_kubernetes_cluster.this[0].id
  cluster_internet           = false
  cluster_intranet           = true
  cluster_intranet_subnet_id = var.subnet_ids["app-a"]

  depends_on = [tencentcloud_kubernetes_serverless_node_pool.super]
}

# --- Cloud Native API Gateway (rest-api only; EO origin cutover later) ---

resource "tencentcloud_tse_cngw_gateway" "rest" {
  count = var.enable_api_gateway ? 1 : 0

  name                       = "${local.name_prefix}-cngw-rest"
  description                = "BimoBond ${var.env} CNAG for rest-api"
  type                       = "kong"
  gateway_version            = var.api_gateway_version
  feature_version            = var.api_gateway_feature_version
  engine_region              = var.region
  trade_type                 = 0 # postpaid
  enable_cls                 = false
  internet_max_bandwidth_out = 0 # VPC-only until EO points at GW

  node_config {
    number        = var.api_gateway_node_count
    specification = var.api_gateway_node_spec
  }

  vpc_config {
    vpc_id    = var.vpc_id
    subnet_id = var.subnet_ids["app-a"]
  }

  tags = local.tags

  depends_on = [tencentcloud_clb_instance.public]
}

resource "tencentcloud_tse_cngw_service" "rest_api" {
  count = var.enable_api_gateway ? 1 : 0

  gateway_id    = tencentcloud_tse_cngw_gateway.rest[0].id
  name          = "${local.name_prefix}-rest-api"
  path          = "/"
  protocol      = "http"
  retries       = 3
  timeout       = 60000
  upstream_type = "HostIP"

  upstream_info {
    algorithm  = "round-robin"
    host       = local.clb_public_origin
    port       = 80
    slow_start = 0
  }

  depends_on = [tencentcloud_clb_listener.public_http]
}

resource "tencentcloud_tse_cngw_route" "rest_api" {
  count = var.enable_api_gateway ? 1 : 0

  gateway_id  = tencentcloud_tse_cngw_gateway.rest[0].id
  service_id  = tencentcloud_tse_cngw_service.rest_api[0].service_id
  route_name  = "${local.name_prefix}-rest-api"
  protocols   = ["http", "https"]
  paths       = ["/"]
  hosts       = [local.edgeone_api_host]
  methods     = ["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS", "HEAD"]
  strip_path  = false
  preserve_host = true
}

# Next: EdgeOne api.* origin → CNAG; HTTPS certs; EdgeOne DDoS Defender (prod);
# re-bind clb-public SG to eo-origin template group.
