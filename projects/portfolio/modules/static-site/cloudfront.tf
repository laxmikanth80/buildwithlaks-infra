# Lets CloudFront sign its requests to the private bucket (replaces legacy OAI).
resource "aws_cloudfront_origin_access_control" "site" {
  name                              = "${var.domain}-s3"
  description                       = "CloudFront access to the ${var.domain} site bucket"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# AWS-managed policy: long caching, gzip/brotli, no cookies/query strings in the cache key.
data "aws_cloudfront_cache_policy" "optimized" {
  name = "Managed-CachingOptimized"
}

resource "aws_cloudfront_distribution" "site" {
  #checkov:skip=CKV2_AWS_47:No WAF (see CKV_AWS_68) and no Java backend
  #checkov:skip=CKV_AWS_86:Access logging deferred to P1 observability (needs log bucket + lifecycle)
  #checkov:skip=CKV_AWS_68:Static site with no forms/API; WAF (~$5+/mo) not justified on a $50 budget
  #checkov:skip=CKV_AWS_310:Single S3 origin (99.99% available); cross-region failover not worth it for a portfolio
  #checkov:skip=CKV_AWS_374:Public portfolio meant for a global audience; no geo restriction
  enabled             = true
  comment             = "${var.domain} website"
  aliases             = [var.domain, "www.${var.domain}"]
  default_root_object = "index.html"
  is_ipv6_enabled     = true
  http_version        = "http2and3"
  price_class         = "PriceClass_100" # edges in North America + Europe (cheapest)

  origin {
    origin_id                = "s3-site"
    domain_name              = aws_s3_bucket.site.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }

  default_cache_behavior {
    target_origin_id           = "s3-site"
    viewer_protocol_policy     = "redirect-to-https" # http:// → 301 to https://
    allowed_methods            = ["GET", "HEAD"]     # read-only site
    cached_methods             = ["GET", "HEAD"]
    compress                   = true
    cache_policy_id            = data.aws_cloudfront_cache_policy.optimized.id
    response_headers_policy_id = aws_cloudfront_response_headers_policy.security.id

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.viewer_request.arn
    }
  }

  # Missing file → S3 says 403 (CloudFront can't list the bucket) → show our 404 page.
  custom_error_response {
    error_code            = 403
    response_code         = 404
    response_page_path    = "/404.html"
    error_caching_min_ttl = 60
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    acm_certificate_arn      = aws_acm_certificate_validation.site.certificate_arn
    ssl_support_method       = "sni-only"     # free; dedicated-IP SSL costs $600/month
    minimum_protocol_version = "TLSv1.2_2021" # no TLS 1.0/1.1
  }
}
