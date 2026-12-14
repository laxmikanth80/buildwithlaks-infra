# A customer-managed KMS key with automatic rotation.
# Used by EKS for envelope encryption of Kubernetes Secrets in etcd.
#
# Rotation: KMS creates new key material on schedule and keeps the old material, so
# data encrypted before the rotation still decrypts. Nothing to re-encrypt by hand.

data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

# Key policy: the account (root) administers the key. This delegates access to IAM,
# so roles get kms:* only through their own IAM policies (EKS's cluster role gets
# encrypt/decrypt from the EKS module). Without this statement nobody, not even an
# admin, could ever manage the key again.
data "aws_iam_policy_document" "key" {
  #checkov:skip=CKV_AWS_111:Key policy, not an IAM policy: Resource "*" means this key only, and root delegation is the AWS default.
  #checkov:skip=CKV_AWS_356:Same: in a key policy "*" can only refer to the key itself.
  #checkov:skip=CKV_AWS_109:Same: the account must be able to manage its own key, or the key becomes unmanageable.
  statement {
    sid       = "AccountAdministersKeyViaIAM"
    actions   = ["kms:*"]
    resources = ["*"] # in a key policy, "*" means "this key"
    principals {
      type        = "AWS"
      identifiers = ["arn:${data.aws_partition.current.partition}:iam::${data.aws_caller_identity.current.account_id}:root"]
    }
  }
}

resource "aws_kms_key" "this" {
  description             = var.description
  enable_key_rotation     = true
  rotation_period_in_days = var.rotation_period_in_days
  deletion_window_in_days = 30 # the longest safety net: a deleted key = unreadable data
  policy                  = data.aws_iam_policy_document.key.json
}

resource "aws_kms_alias" "this" {
  name          = "alias/${var.alias}"
  target_key_id = aws_kms_key.this.key_id
}
