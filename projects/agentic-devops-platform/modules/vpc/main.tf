# Our own VPC for EKS: public / private / intra subnets across AZs.
# The default route of the private subnets is NOT set here: the session-layer NAT
# module adds it, so the VPC stays free when no cluster is running.

locals {
  # Key everything by AZ ID, so adding an AZ later never renumbers existing subnets.
  az_index = { for i, az in var.azs : az => i }
}

check "subnet_counts" {
  assert {
    condition = alltrue([for l in [var.public_subnets, var.private_subnets, var.intra_subnets] :
    length(l) == length(var.azs)])
    error_message = "public_subnets, private_subnets and intra_subnets need one CIDR per AZ."
  }
}

resource "aws_vpc" "this" {
  #checkov:skip=CKV2_AWS_11:Flow logs are planned for M6 (observability), to S3 with short retention.
  cidr_block           = var.cidr
  enable_dns_support   = true # EKS needs both DNS settings for private endpoint access
  enable_dns_hostnames = true
  tags                 = { Name = var.name }
}

# AWS creates a default security group that allows all traffic inside the VPC.
# Managing it with no rules strips those rules, so nothing can use it by accident.
resource "aws_default_security_group" "this" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.name}-default-deny" }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = var.name }
}

# ---------- public: NLB + NAT instance ----------
resource "aws_subnet" "public" {
  for_each             = local.az_index
  vpc_id               = aws_vpc.this.id
  availability_zone_id = each.key
  cidr_block           = var.public_subnets[each.value]
  # No auto public IPs: only what we choose (NAT instance, NLB) gets one.
  map_public_ip_on_launch = false

  tags = {
    Name                     = "${var.name}-public-${each.key}"
    "kubernetes.io/role/elb" = "1" # AWS LB Controller puts internet-facing LBs here
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.name}-public" }
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table_association" "public" {
  for_each       = aws_subnet.public
  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# ---------- private: nodes + pods ----------
resource "aws_subnet" "private" {
  for_each             = local.az_index
  vpc_id               = aws_vpc.this.id
  availability_zone_id = each.key
  cidr_block           = var.private_subnets[each.value]

  tags = {
    Name                              = "${var.name}-private-${each.key}"
    "kubernetes.io/role/internal-elb" = "1"              # internal LBs go here
    "karpenter.sh/discovery"          = var.cluster_name # Karpenter launches nodes here
  }
}

# One route table per AZ, so a NAT per AZ is possible later without moving subnets.
resource "aws_route_table" "private" {
  for_each = local.az_index
  vpc_id   = aws_vpc.this.id
  tags     = { Name = "${var.name}-private-${each.key}" }
}

resource "aws_route_table_association" "private" {
  for_each       = aws_subnet.private
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private[each.key].id
}

# ---------- intra: EKS control-plane ENIs, no internet ----------
resource "aws_subnet" "intra" {
  for_each             = local.az_index
  vpc_id               = aws_vpc.this.id
  availability_zone_id = each.key
  cidr_block           = var.intra_subnets[each.value]
  tags                 = { Name = "${var.name}-intra-${each.key}" }
}

resource "aws_route_table" "intra" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = "${var.name}-intra" }
}

resource "aws_route_table_association" "intra" {
  for_each       = aws_subnet.intra
  subnet_id      = each.value.id
  route_table_id = aws_route_table.intra.id
}

# ---------- S3 gateway endpoint (free) ----------
# ECR image layers are served from S3: this keeps image pulls off the NAT.
data "aws_region" "current" {}

resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [for rt in aws_route_table.private : rt.id]
  tags              = { Name = "${var.name}-s3" }
}
