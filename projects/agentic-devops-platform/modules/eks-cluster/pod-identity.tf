# Pod Identity: a pod's service account is mapped to an IAM role. The Pod Identity
# agent (a DaemonSet) hands the pod temporary credentials for that role.
# Pattern for every AWS-calling controller from now on (Karpenter, LBC, ESO, agents).

data "aws_iam_policy_document" "pod_identity_trust" {
  statement {
    actions = ["sts:AssumeRole", "sts:TagSession"] # TagSession: adds cluster/namespace/SA as session tags
    principals {
      type        = "Service"
      identifiers = ["pods.eks.amazonaws.com"]
    }
  }
}

# EBS CSI driver: creates, attaches and deletes EBS volumes for PersistentVolumeClaims.
resource "aws_iam_role" "ebs_csi" {
  name_prefix        = "${var.cluster_name}-ebs-csi-"
  assume_role_policy = data.aws_iam_policy_document.pod_identity_trust.json
}

resource "aws_iam_role_policy_attachment" "ebs_csi" {
  role       = aws_iam_role.ebs_csi.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
}
