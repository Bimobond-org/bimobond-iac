# DRY 20-data inputs. Per-env sizing overrides live in env.hcl locals.data / locals.redis / cos days.

locals {
  env_vars = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  e        = local.env_vars.locals
}

dependency "foundation" {
  config_path = "${get_terragrunt_dir()}/../10-foundation"

  mock_outputs = {
    vpc_id = "vpc-mock"
    subnet_ids = {
      "data-a" = "subnet-mock-data-a"
      "data-b" = "subnet-mock-data-b"
      "app-a"  = "subnet-mock-app-a"
    }
    security_group_ids = {
      "data" = "sg-mock-data"
      "app"  = "sg-mock-app"
      "ops"  = "sg-mock-ops"
    }
    default_route_table_id = "rtb-mock"
  }
  mock_outputs_allowed_terraform_commands = ["validate", "plan"]
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/..//stacks/20-data"
}

inputs = {
  env                = local.e.env
  region             = local.e.region
  cost_center        = local.e.cost_center
  vpc_id             = dependency.foundation.outputs.vpc_id
  subnet_ids         = dependency.foundation.outputs.subnet_ids
  security_group_ids = dependency.foundation.outputs.security_group_ids

  postgres                 = local.e.postgres
  redis                    = local.e.redis
  cos_uploads_expire_days  = local.e.cos_uploads_expire_days
}
