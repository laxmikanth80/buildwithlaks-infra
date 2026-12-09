output "plan_role_arn" {
  description = "GitHub secret AWS_PLAN_ROLE_ARN"
  value       = aws_iam_role.plan.arn
}

output "apply_role_arn" {
  description = "GitHub environment secret AWS_APPLY_ROLE_ARN"
  value       = aws_iam_role.apply.arn
}
