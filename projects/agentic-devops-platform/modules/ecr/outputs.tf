# Maps keyed by the short repo name (e.g. "session-operator"), so a consumer picks
# one with repository_urls["session-operator"] and adding a repo never shifts others.

output "repository_urls" {
  description = "Image address per repository, for docker push/pull and Pod specs."
  value       = { for k, r in aws_ecr_repository.this : k => r.repository_url }
}

output "repository_arns" {
  description = "ARN per repository, for IAM policies that need exactly these repos."
  value       = { for k, r in aws_ecr_repository.this : k => r.arn }
}

output "push_role_arn" {
  description = "Role GitHub Actions assumes to push images (goes into the AWS_ECR_PUSH_ROLE_ARN secret)."
  value       = aws_iam_role.push.arn
}
