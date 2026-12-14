output "vpc_id" {
  value = aws_vpc.this.id
}

output "vpc_cidr" {
  value = aws_vpc.this.cidr_block
}

# Lists follow the order of var.azs.
output "public_subnet_ids" {
  value = [for az in var.azs : aws_subnet.public[az].id]
}

output "private_subnet_ids" {
  value = [for az in var.azs : aws_subnet.private[az].id]
}

output "intra_subnet_ids" {
  value = [for az in var.azs : aws_subnet.intra[az].id]
}

# The NAT module adds its 0.0.0.0/0 route to these.
output "private_route_table_ids" {
  value = [for az in var.azs : aws_route_table.private[az].id]
}
