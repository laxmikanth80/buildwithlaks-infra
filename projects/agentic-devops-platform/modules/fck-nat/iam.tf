# Instance role: attach the static ENI at boot, plus SSM Session Manager for shell
# access (no SSH keys, no port 22 open).

data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "nat" {
  name_prefix        = "${var.name}-"
  assume_role_policy = data.aws_iam_policy_document.assume.json
}

resource "aws_iam_instance_profile" "nat" {
  name_prefix = "${var.name}-"
  role        = aws_iam_role.nat.name
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.nat.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Tag-based access (ABAC): the instance may only touch ENIs and instances tagged
# fck-nat=<name>, i.e. its own. No account ID or resource ID needs to be hard-coded.
data "aws_iam_policy_document" "eni" {
  statement {
    actions   = ["ec2:AttachNetworkInterface", "ec2:ModifyNetworkInterfaceAttribute"]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "aws:ResourceTag/fck-nat"
      values   = [var.name]
    }
  }
}

resource "aws_iam_role_policy" "eni" {
  name   = "attach-static-eni"
  role   = aws_iam_role.nat.id
  policy = data.aws_iam_policy_document.eni.json
}
