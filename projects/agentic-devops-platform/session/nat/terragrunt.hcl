# SESSION unit: applied only by the session workflow, never by CI on merge
# (plan.sh / apply.sh only look under live/). Costs money while it exists.

include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../modules//fck-nat" # nat → session → agentic-devops-platform/modules
}

# Reads the outputs of the always-on network unit from its state.
dependency "network" {
  config_path = "../../live/core/network"
}

inputs = {
  name                    = "adp-nat"
  vpc_id                  = dependency.network.outputs.vpc_id
  vpc_cidr                = dependency.network.outputs.vpc_cidr
  public_subnet_id        = dependency.network.outputs.public_subnet_ids[0] # use1-az1
  private_route_table_ids = dependency.network.outputs.private_route_table_ids
}
