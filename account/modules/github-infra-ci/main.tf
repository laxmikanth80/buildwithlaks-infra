data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

locals {
  sub_prefix = "repo:${var.github_repo_subject}"
}

# ---------------------------------------------------------------- PLAN role
# Pull requests only. Read-only AWS access + Terraform lock files.

data "aws_iam_policy_document" "plan_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["${local.sub_prefix}:pull_request"]
    }
  }
}

resource "aws_iam_role" "plan" {
  name                 = "infra-ci-plan"
  description          = "GitHub Actions: terragrunt plan on pull requests (read-only)"
  assume_role_policy   = data.aws_iam_policy_document.plan_trust.json
  max_session_duration = 3600
}

# AWS-managed: read (describe/list/get) almost everything, change nothing.
resource "aws_iam_role_policy_attachment" "plan_readonly" {
  role       = aws_iam_role.plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

data "aws_iam_policy_document" "plan_extra" {
  # Terraform writes a small .tflock file next to the state while planning.
  statement {
    sid       = "StateLockFiles"
    actions   = ["s3:PutObject", "s3:DeleteObject"]
    resources = ["arn:aws:s3:::${var.state_bucket}/*.tflock"]
  }

  # PR code is untrusted: never let it read secret VALUES.
  # Exception: AWS's own public parameters (/aws/service/..., no account in the ARN),
  # e.g. the EKS-optimized AMI version a node group plan must read. Not secrets.
  statement {
    sid           = "NoSecretValuesSSM"
    effect        = "Deny"
    actions       = ["ssm:GetParameter", "ssm:GetParameters", "ssm:GetParametersByPath"]
    not_resources = ["arn:aws:ssm:*::parameter/aws/service/*"]
  }
  statement {
    sid       = "NoSecretValuesSecretsManager"
    effect    = "Deny"
    actions   = ["secretsmanager:GetSecretValue"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "plan_extra" {
  name   = "state-lock-and-no-secrets"
  role   = aws_iam_role.plan.id
  policy = data.aws_iam_policy_document.plan_extra.json
}

# --------------------------------------------------------------- APPLY role
# Only jobs using the protected GitHub environment (approval + main only).

data "aws_iam_policy_document" "apply_trust" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["${local.sub_prefix}:environment:${var.apply_environment}"]
    }
  }
}

resource "aws_iam_role" "apply" {
  name                 = "infra-ci-apply"
  description          = "GitHub Actions: terragrunt apply from the ${var.apply_environment} environment"
  assume_role_policy   = data.aws_iam_policy_document.apply_trust.json
  max_session_duration = 3600
}

# Terraform manages IAM, CloudFront, DNS, later EKS: it needs broad rights.
# Protection = the trust policy above + the environment's approval rule.
resource "aws_iam_role_policy_attachment" "apply_admin" {
  #checkov:skip=CKV_AWS_274:Apply role manages IAM/DNS/CloudFront; only main + production approval can assume it. Backlog: least privilege via IAM Access Analyzer
  role       = aws_iam_role.apply.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

# ── AI plan review (CI-6): the plan role may invoke only the listed Bedrock models ──
data "aws_region" "current" {}

data "aws_iam_policy_document" "plan_ai_review" {
  statement {
    sid     = "InvokeReviewModelOnly"
    actions = ["bedrock:InvokeModel"] # Converse API uses this permission
    resources = [for id in var.ai_review_model_ids :
    "arn:aws:bedrock:${data.aws_region.current.region}::foundation-model/${id}"]
  }
}

resource "aws_iam_role_policy" "plan_ai_review" {
  name   = "ai-plan-review-bedrock"
  role   = aws_iam_role.plan.id
  policy = data.aws_iam_policy_document.plan_ai_review.json
}
