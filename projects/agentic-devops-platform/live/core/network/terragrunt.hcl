include "root" {
  path = find_in_parent_folders("root.hcl") # finds projects/agentic-devops-platform/root.hcl
}

terraform {
  source = "../../../modules//vpc" # network → core → live → agentic-devops-platform/modules
}

# 10.40.0.0/16: no overlap with the CKA lab (pods 10.244/16, services 10.96/12),
# Docker (172.17/16) or home (192.168.x). Room left for more subnets later.
inputs = {
  name         = "adp"
  cidr         = "10.40.0.0/16"
  azs          = ["use1-az1", "use1-az2"]
  cluster_name = "adp-eks"

  public_subnets  = ["10.40.0.0/24", "10.40.1.0/24"]   # 256 IPs each
  intra_subnets   = ["10.40.2.0/28", "10.40.2.16/28"]  # 16 IPs each
  private_subnets = ["10.40.32.0/19", "10.40.64.0/19"] # 8,192 IPs each
}
