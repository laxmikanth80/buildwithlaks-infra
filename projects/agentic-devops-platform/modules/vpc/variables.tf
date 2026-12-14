variable "name" {
  description = "Name prefix for every resource (Name tag)."
  type        = string
}

variable "cidr" {
  description = "VPC CIDR. Must not overlap networks we may connect later (CKA lab, home, VPN)."
  type        = string

  validation {
    condition     = can(cidrhost(var.cidr, 0))
    error_message = "cidr must be a valid IPv4 CIDR, e.g. 10.40.0.0/16."
  }
}

variable "azs" {
  description = "AZ IDs (e.g. use1-az1), not names: names are shuffled per account, IDs are not."
  type        = list(string)

  validation {
    condition     = length(var.azs) >= 2
    error_message = "EKS needs subnets in at least 2 AZs."
  }
  validation {
    # use1-az3 has no capacity for EKS control planes: a classic first-apply failure.
    condition     = !contains(var.azs, "use1-az3")
    error_message = "use1-az3 does not support EKS control planes."
  }
}

variable "public_subnets" {
  description = "One CIDR per AZ, same order as azs. For the internet-facing NLB and the NAT instance."
  type        = list(string)
}

variable "private_subnets" {
  description = "One CIDR per AZ. Nodes AND pods live here (VPC CNI gives each pod a VPC IP), so make them big."
  type        = list(string)
}

variable "intra_subnets" {
  description = "One CIDR per AZ. EKS control-plane ENIs only. No route to the internet."
  type        = list(string)
}

variable "cluster_name" {
  description = "EKS cluster name, used for the karpenter.sh/discovery subnet tag."
  type        = string
}
