# Container image repositories for the agentic-devops-platform (ECR).
#
# Persistent on purpose (applied from live/, not session/): an image must exist
# BEFORE a session cluster starts, or the nodes have nothing to pull.

resource "aws_ecr_repository" "this" {
  # One module, many repos: session-operator now, Pulse and OpsPilot later.
  # for_each on a set keys each repo by its name, so adding a repo never
  # renumbers or recreates the others (count would).
  for_each = toset(var.repositories)

  # "adp/session-operator": the prefix groups this project's repos, and the push
  # role's policy can then match adp/* only.
  name = "${var.name_prefix}/${each.key}"

  # A tag can never be pushed twice. We tag with the git SHA, so ":abc123" always
  # means that exact commit: reproducible deploys, rollback = previous SHA, and
  # nobody can quietly swap the image behind a running tag.
  image_tag_mutability = "IMMUTABLE"

  # Free basic CVE scan of every pushed image (results in the ECR console/API).
  image_scanning_configuration {
    scan_on_push = true
  }

  # Encrypt image layers with KMS instead of the default AES-256. Without kms_key,
  # ECR uses the AWS-managed key aws/ecr: no monthly key fee, and Checkov's
  # CKV_AWS_136 passes.
  encryption_configuration {
    encryption_type = "KMS"
  }
}

# Without a lifecycle policy ECR keeps every image forever, and each merge to main
# pushes a new one. Rules are evaluated lowest rulePriority first.
resource "aws_ecr_lifecycle_policy" "this" {
  for_each   = aws_ecr_repository.this # same keys as the repos: one policy each
  repository = each.value.name

  policy = jsonencode({
    rules = [
      {
        # Leftovers from interrupted pushes: nobody can deploy them by tag.
        rulePriority = 1
        description  = "Expire untagged images after 1 day"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 1
        }
        action = { type = "expire" }
      },
      {
        # Keep the newest N images, so the last N commits can still be rolled back to.
        # ECR requires a tagStatus "any" rule to have the highest rulePriority.
        rulePriority = 2
        description  = "Keep only the last ${var.keep_last_images} images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = var.keep_last_images
        }
        action = { type = "expire" }
      },
    ]
  })
}

# --- Push role for GitHub Actions (OIDC, no stored AWS keys) ---------------------

# The one-per-account GitHub OIDC provider lives in account/live/github-oidc.
# Looked up here, never managed here.
data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

# TRUST: WHO may assume the role.
data "aws_iam_policy_document" "push_trust" {
  statement {
    sid     = "GitHubActionsOIDC"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }

    # The token must be meant for AWS STS.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # Only this repo, only this branch: exact match, no wildcards. Pull requests
    # get a different sub (":pull_request"), so a PR can never push an image,
    # even if it edits the workflow. The immutable sub carries numeric
    # owner/repo IDs, so a re-created repo with the same NAME never matches.
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_repo_subject}:ref:refs/heads/${var.github_branch}"]
    }
  }
}

resource "aws_iam_role" "push" {
  name                 = var.push_role_name
  description          = "GitHub Actions image push to ${var.name_prefix}/* ECR repos from ${var.github_branch}"
  assume_role_policy   = data.aws_iam_policy_document.push_trust.json
  max_session_duration = 3600 # 1 hour: plenty for a build and push
}

# PERMISSIONS: WHAT the role can do.
data "aws_iam_policy_document" "push" {
  # docker login. AWS has no resource-level control for this action, so "*" is the
  # only valid value. It only returns a registry password; every real action
  # below is still limited to our repos.
  statement {
    sid       = "EcrLogin"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  # Push and read back, on this module's repos only (exact ARNs, not a wildcard).
  statement {
    sid = "PushToOurRepos"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:DescribeImages",
    ]
    resources = [for r in aws_ecr_repository.this : r.arn]
  }
}

# Inline policy: belongs to this role only, created and deleted with it.
resource "aws_iam_role_policy" "push" {
  name   = "push-images"
  role   = aws_iam_role.push.id
  policy = data.aws_iam_policy_document.push.json
}
