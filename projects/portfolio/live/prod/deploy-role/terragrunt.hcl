include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../../modules//github-deploy-role"
}

# Read outputs from the site unit. Terragrunt also learns: apply site BEFORE deploy-role.
dependency "site" {
  config_path = "../site"

  # Placeholder values so `plan` works on a fresh setup where site isn't applied yet.
  # Never used for apply.
  mock_outputs = {
    bucket_arn       = "arn:aws:s3:::mock-bucket"
    distribution_arn = "arn:aws:cloudfront::123456789012:distribution/MOCK"
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate", "plan"]
}

inputs = {
  role_name        = "portfolio-site-deploy"
  github_repo      = "laxmikanth80/buildwithlaks"
  github_branch    = "main"
  bucket_arn       = dependency.site.outputs.bucket_arn
  distribution_arn = dependency.site.outputs.distribution_arn
}
