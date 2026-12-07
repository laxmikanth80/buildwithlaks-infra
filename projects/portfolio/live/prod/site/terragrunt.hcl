include "root" {
  path = find_in_parent_folders("root.hcl")   # finds projects/portfolio/root.hcl (nearest)
}

locals {
  common = read_terragrunt_config(find_in_parent_folders("common.hcl")).locals
}

terraform {
  source = "../../../modules//static-site"   # site → prod → live → portfolio/modules
}

inputs = {
  domain = local.common.domain
}
