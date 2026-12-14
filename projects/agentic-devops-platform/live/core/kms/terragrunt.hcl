include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../../modules//kms-key" # kms → core → live → agentic-devops-platform/modules
}

# Persistent on purpose: ~$1/month (rotations add up to $2 more, then stop growing).
# A key per session would leave a trail of keys waiting 7-30 days for deletion.
inputs = {
  alias                   = "adp-eks-secrets"
  description             = "Envelope encryption of Kubernetes Secrets for the adp-eks cluster"
  rotation_period_in_days = 90
}
