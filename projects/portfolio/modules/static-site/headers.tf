# Security headers stamped on every response at the edge.
resource "aws_cloudfront_response_headers_policy" "security" {
  #checkov:skip=CKV_AWS_259:HSTS is on (1y, subdomains); preload left off on purpose because it is hard to undo
  name    = "${replace(var.domain, ".", "-")}-security-headers"
  comment = "Security headers for ${var.domain}"

  security_headers_config {
    strict_transport_security {
      access_control_max_age_sec = 31536000 # 1 year
      include_subdomains         = true
      preload                    = false # enable later: preload is hard to undo
      override                   = true
    }
    content_security_policy {
      content_security_policy = var.content_security_policy
      override                = true
    }
    frame_options {
      frame_option = "DENY"
      override     = true
    }
    content_type_options {
      override = true # X-Content-Type-Options: nosniff
    }
    referrer_policy {
      referrer_policy = "strict-origin-when-cross-origin"
      override        = true
    }
    xss_protection {
      protection = false # sends "X-XSS-Protection: 0": the old filter is itself a risk
      override   = true
    }
  }

  custom_headers_config {
    items {
      header   = "Permissions-Policy"
      value    = "camera=(), microphone=(), geolocation=(), payment=(), usb=()"
      override = true
    }
  }
}

# www -> apex redirect and /path/ -> /path/index.html rewrite.
resource "aws_cloudfront_function" "viewer_request" {
  name    = "${replace(var.domain, ".", "-")}-viewer-request"
  runtime = "cloudfront-js-2.0"
  comment = "www to apex redirect; folder paths to index.html"
  publish = true # publish to LIVE so the distribution uses the latest code
  code    = file("${path.module}/functions/viewer-request.js")
}
