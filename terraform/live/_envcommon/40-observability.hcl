# DRY 40-observability inputs. Gated by enable_observability in env.hcl.

locals {
  env_vars = read_terragrunt_config(find_in_parent_folders("env.hcl"))
  e        = local.env_vars.locals
}

dependency "foundation" {
  config_path = "${get_terragrunt_dir()}/../10-foundation"

  mock_outputs = {
    vpc_id = "vpc-mock"
    subnet_ids = {
      "app-a" = "subnet-mock-app-a"
      "app-b" = "subnet-mock-app-b"
    }
  }
  mock_outputs_allowed_terraform_commands = ["validate", "plan"]
}

terraform {
  source = "${dirname(find_in_parent_folders("root.hcl"))}/..//stacks/40-observability"
}

inputs = {
  env                  = local.e.env
  region               = local.e.region
  cost_center          = local.e.cost_center
  vpc_id               = dependency.foundation.outputs.vpc_id
  subnet_ids           = dependency.foundation.outputs.subnet_ids
  enable_observability = try(local.e.enable_observability, false)
  availability_zone    = try(local.e.observability_zone, "me-saudi-arabia-1")
}
