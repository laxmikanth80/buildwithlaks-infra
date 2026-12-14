# SESSION unit: the EKS cluster. Applied only by the session workflow.
# ~$0.10/h control plane + 2 x t4g.medium (~$0.07/h) while it exists.

include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../modules//eks-cluster" # eks → session → agentic-devops-platform/modules
}

dependency "network" {
  config_path = "../../live/core/network"
}

dependency "kms" {
  config_path = "../../live/core/kms"
}

# Nodes in private subnets have no internet without the NAT: create it first,
# destroy it last.
dependencies {
  paths = ["../nat"]
}

inputs = {
  cluster_name       = "adp-eks" # matches the karpenter.sh/discovery subnet tag
  kubernetes_version = "1.37"

  vpc_id                   = dependency.network.outputs.vpc_id
  subnet_ids               = dependency.network.outputs.private_subnet_ids
  control_plane_subnet_ids = dependency.network.outputs.intra_subnet_ids
  kms_key_arn              = dependency.kms.outputs.key_arn

  # Open for now (IAM auth still required). The session workflow will narrow this
  # to your IP + the runner's IP.
  public_access_cidrs = ["0.0.0.0/0"]
}
