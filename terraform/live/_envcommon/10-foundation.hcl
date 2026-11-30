locals {
  env_vars  = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  e         = local.env_vars.locals
  vpc_cidr  = local.e.vpc_cidr
  subnets = {
    public-a = {
      cidr_block        = cidrsubnet(local.vpc_cidr, 7, 0)
      availability_zone = "me-saudi-arabia-1"
      tier              = "public"
    }
    public-b = {
      cidr_block        = cidrsubnet(local.vpc_cidr, 7, 1)
      availability_zone = "me-saudi-arabia-2"
      tier              = "public"
    }
    app-a = {
      cidr_block        = cidrsubnet(local.vpc_cidr, 4, 1)
      availability_zone = "me-saudi-arabia-1"
      tier              = "app"
    }
    app-b = {
      cidr_block        = cidrsubnet(local.vpc_cidr, 4, 2)
      availability_zone = "me-saudi-arabia-2"
      tier              = "app"
    }
    data-a = {
      cidr_block        = cidrsubnet(local.vpc_cidr, 7, 32)
      availability_zone = "me-saudi-arabia-1"
      tier              = "data"
    }
    data-b = {
      cidr_block        = cidrsubnet(local.vpc_cidr, 7, 33)
      availability_zone = "me-saudi-arabia-2"
      tier              = "data"
    }
    ops-a = {
      cidr_block        = cidrsubnet(local.vpc_cidr, 8, 200)
      availability_zone = "me-saudi-arabia-1"
      tier              = "ops"
    }
  }
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/..//stacks/10-foundation"
}

inputs = {
  env             = local.e.env
  region          = local.e.region
  cost_center     = local.e.cost_center
  vpc_cidr        = local.vpc_cidr
  subnets         = local.subnets
  admin_cidrs          = local.e.admin_cidrs
  vpn_client_cidr      = local.e.vpn_client_cidr
  app_ports            = local.e.app_ports
  edgeone_origin_cidrs = try(local.e.edgeone_origin_cidrs, [])
}
