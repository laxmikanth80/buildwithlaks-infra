# Terragrunt config for account/: resources that exist once per AWS account.
locals {
  common  = read_terragrunt_config(find_in_parent_folders("common.hcl")).locals
  project = "account"
}

# Where Terraform state for every unit under account/ is stored.
remote_state {
  backend = "s3"
  generate = {
    path      = "backend.tf"
    if_exists = "overwrite_terragrunt"
  }
  config = {
    bucket       = local.common.state_bucket
    key          = "${local.project}/${path_relative_to_include()}/terraform.tfstate"
    region       = local.common.aws_region
    encrypt      = true
    use_lockfile = true
  }
}

# AWS provider written into every unit, so no unit repeats it.
generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<-PROVIDER
    provider "aws" {
      region = "${local.common.aws_region}"
      default_tags {
        tags = ${jsonencode(merge(local.common.default_tags, { Project = local.project }))}
      }
    }
  PROVIDER
}
