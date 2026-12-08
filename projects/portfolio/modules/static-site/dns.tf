# The hosted zone is owned by account/ (imported in step 5).
# This project only LOOKS IT UP. It never manages the zone itself.
data "aws_route53_zone" "this" {
  name = var.domain
}

locals {
  site_names = toset([var.domain, "www.${var.domain}"])
}

# Apex + www → CloudFront (IPv4). Alias = A record that follows CloudFront's IPs; free queries.
resource "aws_route53_record" "site_a" {
  for_each = local.site_names

  zone_id = data.aws_route53_zone.this.zone_id
  name    = each.value
  type    = "A"

  alias {
    name                   = aws_cloudfront_distribution.site.domain_name
    zone_id                = aws_cloudfront_distribution.site.hosted_zone_id # CloudFront's fixed zone (Z2FDTNDATAQYW2)
    evaluate_target_health = false                                           # CloudFront has no health status to check
  }
}

# Same for IPv6.
resource "aws_route53_record" "site_aaaa" {
  for_each = local.site_names

  zone_id = data.aws_route53_zone.this.zone_id
  name    = each.value
  type    = "AAAA"

  alias {
    name                   = aws_cloudfront_distribution.site.domain_name
    zone_id                = aws_cloudfront_distribution.site.hosted_zone_id
    evaluate_target_health = false
  }
}
