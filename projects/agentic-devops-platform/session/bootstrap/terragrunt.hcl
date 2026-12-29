# SESSION unit: installs the session-operator into the session cluster and creates the
# Session object it guards. Applied only by the session workflow, after session/eks;
# destroyed first, so the operator drains ALBs/NLBs/EBS before the cluster goes.

include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../modules//session-bootstrap"
}

dependency "eks" {
  config_path = "../eks"

  # Between sessions the eks state is empty. Mocks only let `validate` run on PRs; a
  # real plan/apply without a cluster must fail loudly, never plan against a fake one.
  mock_outputs = {
    cluster_name                       = "adp-eks"
    cluster_endpoint                   = "https://mock.eks.invalid"
    cluster_certificate_authority_data = "bW9jaw=="
  }
  mock_outputs_allowed_terraform_commands = ["init", "validate"]
}

dependency "ecr" {
  config_path = "../../live/core/ecr"
}

inputs = {
  cluster_name                       = dependency.eks.outputs.cluster_name
  cluster_endpoint                   = dependency.eks.outputs.cluster_endpoint
  cluster_certificate_authority_data = dependency.eks.outputs.cluster_certificate_authority_data

  # Registry URLs come from state, so the account ID is never in git.
  chart_repository_url = dependency.ecr.outputs.repository_urls["charts/session-operator"]
  image_repository_url = dependency.ecr.outputs.repository_urls["session-operator"]

  # What runs in every session. Change by PR: chart = Chart.yaml version published by
  # CI; digest = "digest" in the session-operator image job summary (buildwithlaks).
  chart_version = "0.1.0"
  image_digest  = "sha256:d8637e3494021db173c9849f071f0b2112f8f3a60ae5fb2887cf44838916c504"
}
