locals {
  env         = "test"
  region      = "me-saudi-arabia"
  cost_center = "bimobond-poc"
  vpc_cidr    = "10.30.0.0/16"

  admin_cidrs     = ["176.224.43.77/32"]
  vpn_client_cidr = "10.100.0.0/24"
  app_ports       = [80]

  postgres = {
    cpu              = 1
    memory           = 2
    storage          = 50
    db_major_version = "15"
  }
  redis = {
    type_id            = 17
    mem_size           = 1024
    redis_replicas_num = 1
  }
  cos_uploads_expire_days = 7

  nat_bandwidth      = 100
  vpn_bandwidth      = 5
  vpn_max_connection = 5
  bastion_cpu        = 2
  bastion_memory     = 4
  enable_vpn_bastion = true

  enable_clb_edgeone = true
  edgeone_plan_id    = "edgeone-3xt4gywozxfu"
  edgeone_zone_name  = "bimobond.com"
  edgeone_area       = "overseas"
  edgeone_origin_cidrs = []

  enable_tke          = true
  tke_cluster_version = "1.34.1"
  tke_service_cidr    = "172.16.0.0/24"
  tke_cluster_level   = "L5"

  enable_api_gateway          = false
  api_gateway_feature_version = "TRIAL"
  api_gateway_node_count      = 2
  api_gateway_node_spec       = "1c2g"

  enable_observability = true
  observability_zone   = "me-saudi-arabia-1"
}
