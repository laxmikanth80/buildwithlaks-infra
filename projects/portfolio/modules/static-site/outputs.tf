output "certificate_arn" {
  description = "Validated ACM certificate, used by CloudFront"
  value       = aws_acm_certificate_validation.site.certificate_arn
}

output "bucket_name" {
  description = "Upload site files here (used by the deploy role and workflow)"
  value       = aws_s3_bucket.site.id
}

output "bucket_arn" {
  description = "Used to scope the deploy role's permissions"
  value       = aws_s3_bucket.site.arn
}

output "distribution_id" {
  description = "Needed for cache invalidations after a deploy"
  value       = aws_cloudfront_distribution.site.id
}

output "distribution_arn" {
  description = "Used to scope the deploy role's invalidation permission"
  value       = aws_cloudfront_distribution.site.arn
}

output "distribution_domain_name" {
  description = "dxxxx.cloudfront.net, the target for the Route 53 alias records (7e)"
  value       = aws_cloudfront_distribution.site.domain_name
}

output "distribution_zone_id" {
  description = "CloudFront's fixed hosted zone ID, needed for alias records"
  value       = aws_cloudfront_distribution.site.hosted_zone_id
}
