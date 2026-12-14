# EKS cluster: the community module does the heavy lifting (cluster, IAM, security
# groups, node group, add-ons). Everything around it is ours: the inputs, the access
# model, Pod Identity roles, and the choices written down here.

# Admins are looked up by name at plan time, so no account ID or random suffix is in Git.
data "aws_iam_roles" "admin" {
  name_regex  = var.admin_role_name_regex
  path_prefix = "/aws-reserved/sso.amazonaws.com/"
}

data "aws_iam_role" "ci" {
  name = var.ci_role_name
}

locals {
  cluster_admin = {
    cluster_admin = {
      policy_arn   = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
      access_scope = { type = "cluster" }
    }
  }
}

module "eks" {
  # Pinned to a commit SHA, like our GitHub Actions: a git tag can be moved, a SHA can't.
  source = "git::https://github.com/terraform-aws-modules/terraform-aws-eks.git?ref=25c846a384bc66d16cc801d2f851431deb38de5d" # v21.30.2

  name               = var.cluster_name
  kubernetes_version = var.kubernetes_version

  # STANDARD = the cluster stops being supported instead of silently moving to
  # extended support, which costs 6x more per hour ($0.60 instead of $0.10).
  upgrade_policy = { support_type = "STANDARD" }

  # ---------- network ----------
  vpc_id                   = var.vpc_id
  subnet_ids               = var.subnet_ids
  control_plane_subnet_ids = var.control_plane_subnet_ids

  # Private endpoint: nodes talk to the API server inside the VPC.
  # Public endpoint: you and GitHub Actions; still needs IAM auth + an access entry.
  endpoint_private_access      = true
  endpoint_public_access       = true
  endpoint_public_access_cidrs = var.public_access_cidrs

  # ---------- secrets encryption (envelope) ----------
  # etcd stores each Secret encrypted with a data key; the data key is encrypted
  # with our KMS key. Reading etcd's disk is useless without KMS access.
  create_kms_key    = false
  encryption_config = { provider_key_arn = var.kms_key_arn, resources = ["secrets"] }

  # ---------- control plane logs (CloudWatch) ----------
  # audit = who did what via the API; authenticator = who logged in as whom.
  enabled_log_types                      = ["audit", "authenticator"]
  cloudwatch_log_group_retention_in_days = 7

  # ---------- who may use the cluster: access entries only ----------
  # API mode = no aws-auth ConfigMap. Access is an AWS resource, reviewable in Terraform.
  # (API_AND_CONFIG_MAP only for the aws-auth -> access entries migration drill.)
  authentication_mode = var.authentication_mode
  # Both humans and CI get an explicit entry, so it never matters who ran the apply.
  enable_cluster_creator_admin_permissions = false
  access_entries = {
    admin = {
      principal_arn       = one(data.aws_iam_roles.admin.arns)
      policy_associations = local.cluster_admin
    }
    ci = {
      principal_arn       = data.aws_iam_role.ci.arn
      policy_associations = local.cluster_admin
    }
  }

  # ---------- pod -> AWS permissions: Pod Identity, not IRSA ----------
  # No OIDC provider to manage; roles are reusable across clusters.
  enable_irsa = false

  # ---------- add-ons (AWS-managed, version-matched to the cluster) ----------
  addons = {
    # before_compute: installed before nodes join, so nodes start with this config.
    vpc-cni = {
      before_compute = true
      # Prefix delegation: each ENI slot holds a /28 (16 IPs) instead of 1 IP.
      # t4g.medium goes from 17 to 110 pods.
      configuration_values = jsonencode({
        env = { ENABLE_PREFIX_DELEGATION = "true", WARM_PREFIX_TARGET = "1" }
      })
    }
    eks-pod-identity-agent = { before_compute = true }
    kube-proxy             = {}
    coredns                = {}
    aws-ebs-csi-driver = {
      pod_identity_association = [{
        role_arn        = aws_iam_role.ebs_csi.arn
        service_account = "ebs-csi-controller-sa"
      }]
    }
  }

  # ---------- system node group ----------
  # Small, on-demand, always 2 (one per AZ). Runs cluster-critical pods; from M2
  # Karpenter launches everything else on right-sized (often Spot) nodes.
  eks_managed_node_groups = {
    system = {
      ami_type       = "AL2023_ARM_64_STANDARD"
      instance_types = var.system_instance_types
      capacity_type  = "ON_DEMAND"
      min_size       = 2
      max_size       = 3
      desired_size   = 2
      labels         = { "node-role" = "system" }
    }
  }
}
