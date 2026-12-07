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

