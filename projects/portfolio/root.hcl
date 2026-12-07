# Terragrunt config for the portfolio project (buildwithlaks.com website).
locals {
  common  = read_terragrunt_config(find_in_parent_folders("common.hcl")).locals
  project = "portfolio"
}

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
