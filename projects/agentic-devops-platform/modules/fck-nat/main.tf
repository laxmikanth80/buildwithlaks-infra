# NAT instance (fck-nat) that heals itself: an auto scaling group of exactly 1.
#
# The trick is a STATIC ENI. Routes and the Elastic IP point at the ENI, not at an
# instance. When the ASG replaces a dead instance, the new one attaches the same ENI
# at boot, so routes and the public IP never change and nothing else needs updating.
#
# Accepted risk: one NAT in one AZ. If that AZ fails, private subnets lose outbound
# internet. A second NAT would double the cost; fine to accept for a lab.

data "aws_ami" "fck_nat" {
  most_recent = true
  owners      = ["568608671756"] # the fck-nat project's publishing account

  filter {
    name   = "name"
    values = ["fck-nat-al2023-*"]
  }
  filter {
    name   = "architecture"
    values = ["arm64"] # matches t4g (Graviton)
  }
}

# ---------- the stable network identity ----------
resource "aws_network_interface" "nat" {
  subnet_id         = var.public_subnet_id
  security_groups   = [aws_security_group.nat.id]
  source_dest_check = false # a NAT forwards packets that are not addressed to itself
  tags              = { Name = var.name, fck-nat = var.name }
}

resource "aws_eip" "nat" {
  #checkov:skip=CKV2_AWS_19:Attached to the static ENI on purpose, so it survives instance replacement.
  domain            = "vpc"
  network_interface = aws_network_interface.nat.id
  tags              = { Name = var.name }
}

resource "aws_security_group" "nat" {
  name        = var.name
  description = "fck-nat: forward traffic from the VPC to the internet"
  vpc_id      = var.vpc_id
  tags        = { Name = var.name }

  ingress {
    description = "Anything from inside the VPC may be NATed"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    #checkov:skip=CKV_AWS_382:A NAT's job is to reach any internet address. Egress is limited in-cluster (Calico, Istio) and inspected in step 2b (GWLB).
    description = "Forwarded traffic to anywhere"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# ---------- the replaceable compute ----------
resource "aws_launch_template" "nat" {
  #checkov:skip=CKV_AWS_88:A NAT instance sits in a public subnet; the primary IP lets it attach the static ENI at boot. SG allows inbound only from the VPC.
  name_prefix   = "${var.name}-"
  image_id      = data.aws_ami.fck_nat.id
  instance_type = var.instance_type

  iam_instance_profile {
    arn = aws_iam_instance_profile.nat.arn
  }

  # Primary ENI. It needs its own public IP so the instance can call the EC2 API
  # at boot to attach the static ENI (before that, it has no other way out).
  network_interfaces {
    device_index                = 0
    associate_public_ip_address = true
    security_groups             = [aws_security_group.nat.id]
  }

  # fck-nat reads this file and moves its NAT onto the static ENI.
  user_data = base64encode(<<-EOT
    #!/bin/bash
    echo "eni_id=${aws_network_interface.nat.id}" >> /etc/fck-nat.conf
    service fck-nat restart
  EOT
  )

  metadata_options {
    http_tokens                 = "required" # IMDSv2 only: blocks SSRF-style credential theft
    http_put_response_hop_limit = 1
  }

  block_device_mappings {
    device_name = data.aws_ami.fck_nat.root_device_name
    ebs {
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = var.name, fck-nat = var.name }
  }
  tag_specifications {
    resource_type = "network-interface"
    tags          = { Name = "${var.name}-primary", fck-nat = var.name }
  }
}

resource "aws_autoscaling_group" "nat" {
  #checkov:skip=CKV2_AWS_15:A NAT instance is a route target, not a service behind a load balancer.
  name                = var.name
  min_size            = 1
  max_size            = 1
  desired_capacity    = 1
  vpc_zone_identifier = [var.public_subnet_id] # same AZ as the static ENI
  health_check_type   = "EC2"

  launch_template {
    id      = aws_launch_template.nat.id
    version = aws_launch_template.nat.latest_version
  }

  # A new AMI or user data rolls the instance. min 0%: with one instance, a short
  # outbound gap is accepted rather than paying for two NATs.
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 0
    }
  }

  tag {
    key                 = "Name"
    value               = var.name
    propagate_at_launch = true
  }
}

# ---------- the handoff: send private subnets' internet traffic to the ENI ----------
resource "aws_route" "private_default" {
  for_each               = toset(var.private_route_table_ids)
  route_table_id         = each.value
  destination_cidr_block = "0.0.0.0/0"
  network_interface_id   = aws_network_interface.nat.id
}
