output "role_arn" {
  description = "Set as the GitHub repo variable AWS_DEPLOY_ROLE_ARN (step 9)"
  value       = aws_iam_role.deploy.arn
}
