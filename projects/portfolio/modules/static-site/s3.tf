data "aws_caller_identity" "current" {}

# Private bucket holding the site files. Only CloudFront can read it.
resource "aws_s3_bucket" "site" {
  #checkov:skip=CKV_AWS_21:Git is the version history; every deploy rebuilds the files
  #checkov:skip=CKV2_AWS_61:No versions or logs to expire; the bucket holds only the current site
  #checkov:skip=CKV_AWS_18:Only CloudFront reads this bucket; access logging belongs on CloudFront (P1)
  #checkov:skip=CKV_AWS_145:SSE-S3 on purpose; KMS would need key grants for CloudFront and adds cost
  #checkov:skip=CKV_AWS_144:Content is rebuilt from Git; cross-region replication not worth it for a portfolio
  #checkov:skip=CKV2_AWS_62:Nothing consumes bucket events
  # Names are global across all AWS customers: add the account ID.
  # Dashes, not dots: dots in bucket names break HTTPS certificate matching.
  bucket = "${replace(var.domain, ".", "-")}-site-${data.aws_caller_identity.current.account_id}"

  # The files are rebuilt from Git, so it's safe to delete them with the bucket.
  force_destroy = true
}

# Belt and braces: block every form of public access.
resource "aws_s3_bucket_public_access_block" "site" {
  bucket                  = aws_s3_bucket.site.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Disable ACLs: access is controlled only by the bucket policy.
resource "aws_s3_bucket_ownership_controls" "site" {
  bucket = aws_s3_bucket.site.id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

# SSE-S3 (AES256), not KMS: with KMS, CloudFront would also need key permissions.
resource "aws_s3_bucket_server_side_encryption_configuration" "site" {
  bucket = aws_s3_bucket.site.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

data "aws_iam_policy_document" "site" {
  # Only THIS CloudFront distribution may read objects.
  statement {
    sid       = "AllowCloudFrontRead"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.site.arn}/*"]

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.site.arn]
    }
  }

  # Refuse any request that isn't HTTPS.
  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.site.arn, "${aws_s3_bucket.site.arn}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "site" {
  bucket = aws_s3_bucket.site.id
  policy = data.aws_iam_policy_document.site.json

  # Apply the public access block first, so the policy is never briefly checked without it.
  depends_on = [aws_s3_bucket_public_access_block.site]
}
