output "certificate_arn" {
  description = "Validated ACM certificate, used by CloudFront"
  value       = aws_acm_certificate_validation.site.certificate_arn
}
