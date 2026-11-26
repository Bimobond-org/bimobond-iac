# DRY foundation inputs — identical topology for every environment.
# Only the VPC base CIDR (and tags) change per env.hcl.

locals {
  env_vars  = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  e         = local.env_vars.locals
  vpc_cidr  = local.e.vpc_cidr
  # Same relative layout for test/staging/prod; non-overlapping base prefixes.
  subnets = {
    public-a = {
      cidr_block        = cidrsubnet(local.vpc_cidr, 7, 0)  # x.x.0.0/23
      availability_zone = "me-saudi-arabia-1"
      tier              = "public"
    }
    public-b = {
      cidr_block        = cidrsubnet(local.vpc_cidr, 7, 1)  # x.x.2.0/23
      availability_zone = "me-saudi-arabia-2"
      tier              = "public"
    }
    app-a = {
      cidr_block        = cidrsubnet(local.vpc_cidr, 4, 1)  # x.x.16.0/20
      availability_zone = "me-saudi-arabia-1"
      tier              = "app"
    }
    app-b = {
      cidr_block        = cidrsubnet(local.vpc_cidr, 4, 2)  # x.x.32.0/20
      availability_zone = "me-saudi-arabia-2"
      tier              = "app"
    }
    data-a = {
      cidr_block        = cidrsubnet(local.vpc_cidr, 7, 32) # x.x.64.0/23
      availability_zone = "me-saudi-arabia-1"
      tier              = "data"
    }
    data-b = {
      cidr_block        = cidrsubnet(local.vpc_cidr, 7, 33) # x.x.66.0/23
      availability_zone = "me-saudi-arabia-2"
      tier              = "data"
    }
    # Bastion / ops (IAC §4): single AZ1 /24
    ops-a = {
      cidr_block        = cidrsubnet(local.vpc_cidr, 8, 200) # x.x.200.0/24
      availability_zone = "me-saudi-arabia-1"
      tier              = "ops"
    }
  }
}

terraform {
  # Copy terraform/ then run stacks/10-foundation so ../../modules/* resolves.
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
