output "arn" {
  description = "Referenced by each project's GitHub deploy roles"
  value       = aws_iam_openid_connect_provider.github.arn
}
