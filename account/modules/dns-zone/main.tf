# The hosted zone Route 53 created when the domain was registered.
# Adopted with an import block, never created by Terraform.
resource "aws_route53_zone" "this" {
  #checkov:skip=CKV2_AWS_38:DNSSEC is in the backlog (KMS key + DS record at the registrar)
  #checkov:skip=CKV2_AWS_39:Query logging costs CloudWatch ingestion; low value for a portfolio
  name    = var.domain
  comment = var.zone_comment

  lifecycle {
    prevent_destroy = true # new zone = new name servers = domain offline
  }
}

# Only these CAs may issue certificates for the domain (wildcards included).
resource "aws_route53_record" "caa" {
  zone_id = aws_route53_zone.this.zone_id
  name    = var.domain
  type    = "CAA"
  ttl     = 3600
  records = [for ca in var.caa_issuers : "0 issue \"${ca}\""]
}

# SPF: this domain sends no email.
# Only ONE TXT record set can exist at the apex: add future TXT values here.
resource "aws_route53_record" "apex_txt" {
  zone_id = aws_route53_zone.this.zone_id
  name    = var.domain
  type    = "TXT"
  ttl     = 3600
  records = ["v=spf1 -all"]
}

# DMARC: receivers must reject mail that claims to be from this domain.
resource "aws_route53_record" "dmarc" {
  zone_id = aws_route53_zone.this.zone_id
  name    = "_dmarc.${var.domain}"
  type    = "TXT"
  ttl     = 3600
  records = ["v=DMARC1; p=reject; sp=reject; adkim=s; aspf=s"]
}
