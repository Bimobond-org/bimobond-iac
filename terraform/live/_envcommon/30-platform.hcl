# DRY 30-platform inputs. NAT + VPN/bastion + dual CLB/EdgeOne.

locals {
  env_vars = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  e        = local.env_vars.locals
}

dependency "foundation" {
  config_path = "${get_terragrunt_dir()}/../10-foundation"

  mock_outputs = {
    vpc_id                 = "vpc-mock"
    default_route_table_id = "rtb-mock"
    subnet_ids = {
      "ops-a"    = "subnet-mock-ops"
      "app-a"    = "subnet-mock-app-a"
      "app-b"    = "subnet-mock-app-b"
      "public-a" = "subnet-mock-public"
    }
    security_group_ids = {
      "ops"          = "sg-mock-ops"
      "app"          = "sg-mock-app"
      "clb-public"   = "sg-mock-clb-public"
      "clb-internal" = "sg-mock-clb-internal"
    }
  }
  mock_outputs_allowed_terraform_commands = ["validate", "plan"]
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/..//stacks/30-platform"
}

inputs = {
  env                    = local.e.env
  region                 = local.e.region
  cost_center            = local.e.cost_center
  vpc_id                 = dependency.foundation.outputs.vpc_id
  vpc_cidr               = local.e.vpc_cidr
  default_route_table_id = dependency.foundation.outputs.default_route_table_id
  subnet_ids             = dependency.foundation.outputs.subnet_ids
  security_group_ids     = dependency.foundation.outputs.security_group_ids
  vpn_client_cidr        = local.e.vpn_client_cidr
  nat_bandwidth          = local.e.nat_bandwidth
  vpn_bandwidth          = try(local.e.vpn_bandwidth, 5)
  vpn_max_connection     = try(local.e.vpn_max_connection, 5)
  bastion_cpu            = try(local.e.bastion_cpu, 2)
  bastion_memory         = try(local.e.bastion_memory, 4)
  enable_vpn_bastion     = try(local.e.enable_vpn_bastion, true)
  bastion_pem_path       = "${get_terragrunt_dir()}/bastion.pem"
  enable_clb_edgeone     = try(local.e.enable_clb_edgeone, false)
  edgeone_plan_id        = try(local.e.edgeone_plan_id, "")
  edgeone_zone_name      = try(local.e.edgeone_zone_name, "")
  edgeone_area           = try(local.e.edgeone_area, "overseas")
  admin_cidrs            = local.e.admin_cidrs
  enable_tke             = try(local.e.enable_tke, false)
  tke_cluster_version    = try(local.e.tke_cluster_version, "1.34.1")
  tke_service_cidr       = try(local.e.tke_service_cidr, "172.16.0.0/24")
  tke_cluster_level      = try(local.e.tke_cluster_level, "L5")
  enable_api_gateway           = try(local.e.enable_api_gateway, false)
  api_gateway_version          = try(local.e.api_gateway_version, "2.5.1")
  api_gateway_feature_version  = try(local.e.api_gateway_feature_version, "TRIAL")
  api_gateway_node_count       = try(local.e.api_gateway_node_count, 2)
  api_gateway_node_spec        = try(local.e.api_gateway_node_spec, "1c2g")
}
