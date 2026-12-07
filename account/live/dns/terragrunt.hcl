include "root" {
  path = find_in_parent_folders("root.hcl")
}

locals {
  common = read_terragrunt_config(find_in_parent_folders("common.hcl")).locals
}

terraform {
  # "//" = copy the whole modules/ folder, then use dns-zone inside it
  source = "../../modules//dns-zone"
}

inputs = {
  domain       = local.common.domain
  zone_comment = "HostedZone created by Route53 Registrar"
  caa_issuers  = ["amazon.com", "letsencrypt.org"]
}

# ONE-TIME: adopt the zone created by the domain registration.
# Remove this block after the first successful apply.
generate "import" {
  path      = "import.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<-IMPORT
    import {
      to = aws_route53_zone.this
      id = "Z00195133PA8I0CV4SX6"
    }
  IMPORT
}
