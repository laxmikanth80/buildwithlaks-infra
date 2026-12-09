include "root" {
  path = find_in_parent_folders("root.hcl")
}

locals {
  common = read_terragrunt_config(find_in_parent_folders("common.hcl")).locals
}

terraform {
  source = "../../modules//github-infra-ci"
}

inputs = {
  # From: gh api repos/laxmikanth80/buildwithlaks-infra/actions/oidc/customization/sub
  github_repo_subject = "laxmikanth80@40916813/buildwithlaks-infra@1486495901"
  apply_environment   = "production"
  state_bucket        = local.common.state_bucket
}
