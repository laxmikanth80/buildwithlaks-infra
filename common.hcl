# Shared by every project. Read by each project's root.hcl.
locals {
  aws_region = "us-east-1"
  domain     = "buildwithlaks.com"

  # Bucket names are global across all AWS customers, so add the account ID
  # to make it unique. Looked up at run time, so the ID never lands in Git.
  state_bucket = "buildwithlaks-tfstate-${get_aws_account_id()}"

  # Added to every AWS resource, so "who made this and why" is always answerable.
  default_tags = {
    Owner     = "laks"
    ManagedBy = "terragrunt"
    Repo      = "buildwithlaks-infra"
  }
}
