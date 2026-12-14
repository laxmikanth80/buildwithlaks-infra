variable "name" {
  description = "Name prefix. Also the value of the fck-nat tag that scopes the instance's IAM permissions."
  type        = string
}

variable "vpc_id" {
  type = string
}

variable "vpc_cidr" {
  description = "Only traffic from inside the VPC may use the NAT."
  type        = string
}

variable "public_subnet_id" {
  description = "Public subnet for the NAT. An ENI lives in one AZ, so the instance always runs in this subnet's AZ."
  type        = string
}

variable "private_route_table_ids" {
  description = "Route tables that get 0.0.0.0/0 -> NAT."
  type        = list(string)
}

variable "instance_type" {
  description = "Graviton nano is plenty for a lab (up to 5 Gbps burst)."
  type        = string
  default     = "t4g.nano"
}
