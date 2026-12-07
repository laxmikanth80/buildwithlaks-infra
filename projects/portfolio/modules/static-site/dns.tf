# The hosted zone is owned by account/ (imported in step 5).
# This project only LOOKS IT UP. It never manages the zone itself.
data "aws_route53_zone" "this" {
  name = var.domain
}
