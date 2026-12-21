variable "name_prefix" {
  description = "Prefix for every repository name (e.g. adp gives adp/<repo>)."
  type        = string
}

variable "repositories" {
  description = "Repository names to create under name_prefix."
  type        = list(string)

  validation {
    # ECR names: lowercase letters, digits, and . _ - / separators.
    condition     = alltrue([for r in var.repositories : can(regex("^[a-z0-9]+(?:[._/-][a-z0-9]+)*$", r))])
    error_message = "Repository names must be lowercase letters, digits, and . _ - / separators."
  }
}

variable "keep_last_images" {
  description = "How many of the newest images each repository keeps (rollback depth)."
  type        = number
  default     = 15

  validation {
    # Fewer than 3 leaves almost nothing to roll back to after a bad deploy.
    condition     = var.keep_last_images >= 3
    error_message = "Keep at least 3 images, so there is always something to roll back to."
  }
}

variable "push_role_name" {
  description = "Name of the IAM role GitHub Actions assumes to push images."
  type        = string
}

variable "github_repo_subject" {
  description = "Repo as it appears in GitHub's immutable OIDC sub claim: owner@ownerId/repo@repoId."
  type        = string
}

variable "github_branch" {
  description = "Only workflows running on this branch may assume the push role."
  type        = string
  default     = "main"
}
