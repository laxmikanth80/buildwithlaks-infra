variable "github_repo_subject" {
  description = "Infra repo in GitHub's immutable sub format: owner@ownerId/repo@repoId"
  type        = string
}

variable "apply_environment" {
  description = "GitHub environment the apply job must use (approval gate)"
  type        = string
}

variable "state_bucket" {
  description = "Terraform state bucket (plan role needs to write lock files there)"
  type        = string
}
