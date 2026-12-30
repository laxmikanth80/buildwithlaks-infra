# Installs the session-operator into a session's EKS cluster and creates the Session
# object it guards. Destroy runs in reverse: the Session first (the operator drains
# ALBs/NLBs/EBS and removes its finalizer), then the operator. See the build log, 5a-3.

data "aws_region" "current" {}

locals {
  # <registry>/adp/charts/session-operator -> registry host, parent path, chart name
  registry     = split("/", var.chart_repository_url)[0]
  chart_parent = dirname(var.chart_repository_url)
  chart_name   = basename(var.chart_repository_url)

  # Fresh EKS token on every call (they expire after 15 min), like kubectl does.
  eks_token_args = ["eks", "get-token", "--cluster-name", var.cluster_name, "--region", data.aws_region.current.region]
}

# ECR login for Helm, the same as `aws ecr get-login-password`. Ephemeral: the
# password is used by the provider and never written to the state file.
ephemeral "aws_ecr_authorization_token" "this" {}

provider "helm" {
  kubernetes = {
    host                   = var.cluster_endpoint
    cluster_ca_certificate = base64decode(var.cluster_certificate_authority_data)
    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = local.eks_token_args
    }
  }
  registries = [{
    url      = "oci://${local.registry}"
    username = ephemeral.aws_ecr_authorization_token.this.user_name
    password = ephemeral.aws_ecr_authorization_token.this.password
  }]
}

provider "kubectl" {
  host                   = var.cluster_endpoint
  cluster_ca_certificate = base64decode(var.cluster_certificate_authority_data)
  load_config_file       = false # never pick up whatever cluster ~/.kube/config points at
  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = local.eks_token_args
  }
}

resource "helm_release" "operator" {
  name             = "session-operator"
  namespace        = var.namespace
  create_namespace = true

  repository = "oci://${local.chart_parent}"
  chart      = local.chart_name
  version    = var.chart_version

  # A failed install is rolled back instead of leaving half an operator; wait = the
  # Deployment is Ready before Terraform continues to the Session.
  atomic  = true
  wait    = true
  timeout = 300

  set = [{
    # The chart appends no tag when the repository contains "@" (tested in CI).
    name  = "manager.image.repository"
    value = "${var.image_repository_url}@${var.image_digest}"
  }]
}

resource "kubectl_manifest" "session" {
  yaml_body = yamlencode({
    apiVersion = "platform.buildwithlaks.com/v1alpha1"
    kind       = "Session"
    metadata   = { name = var.cluster_name }
    spec       = { drainTimeout = "${var.drain_timeout_minutes}m" }
  })

  # Destroy waits until the Session is really gone, i.e. the operator has drained
  # and removed its finalizer, not just "deletion requested".
  wait = true

  # Created after the operator is Ready, destroyed before it is uninstalled.
  depends_on = [helm_release.operator]

  timeouts {
    # Longer than the drain timeout: the operator gives up first (phase DrainTimedOut)
    # and lets deletion continue; Terraform only fails if even that never happens.
    delete = "${var.drain_timeout_minutes + 10}m"
  }
}
