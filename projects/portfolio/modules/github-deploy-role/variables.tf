variable "role_name" {
  description = "Name of the IAM role GitHub Actions assumes"
  type        = string
}

variable "github_repo" {
  description = "owner/repo allowed to assume the role"
  type        = string
}

variable "github_branch" {
  description = "Only workflows running on this branch may assume the role"
  type        = string
}

variable "bucket_arn" {
  description = "Site bucket the role may write to"
  type        = string
}

variable "distribution_arn" {
  description = "CloudFront distribution the role may invalidate"
  type        = string
}

variable "github_repo_subject" {
  description = "Repo as it appears in GitHub's immutable OIDC sub claim: owner@ownerId/repo@repoId"
  type        = string
}
