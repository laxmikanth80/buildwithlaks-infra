variable "cluster_name" {
  type = string
}

variable "kubernetes_version" {
  description = "Pin it: an upgrade is a planned drill (M8), never a side effect of an apply."
  type        = string
}

variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  description = "Private subnets: nodes and pods."
  type        = list(string)
}

variable "control_plane_subnet_ids" {
  description = "Intra subnets: the control plane's ENIs. No internet route."
  type        = list(string)
}

variable "kms_key_arn" {
  description = "Persistent KMS key for envelope encryption of Secrets."
  type        = string
}

variable "public_access_cidrs" {
  description = "Who may reach the public API endpoint (IAM auth still required)."
  type        = list(string)
}

variable "authentication_mode" {
  description = <<-EOT
    API = access entries only (default, recommended). API_AND_CONFIG_MAP = also honour the
    legacy aws-auth ConfigMap; use it for the migration drill. One-way on a live cluster:
    you can go from API_AND_CONFIG_MAP to API, never back.
  EOT
  type        = string
  default     = "API"

  validation {
    condition     = contains(["API", "API_AND_CONFIG_MAP"], var.authentication_mode)
    error_message = "Use API or API_AND_CONFIG_MAP (CONFIG_MAP alone is legacy-only)."
  }
}

variable "admin_role_name_regex" {
  description = "Regex for the IAM Identity Center admin role (its name has a random suffix)."
  type        = string
  default     = "^AWSReservedSSO_AdministratorAccess_"
}

variable "ci_role_name" {
  description = "GitHub Actions role that runs session start/stop."
  type        = string
  default     = "infra-ci-apply"
}

variable "system_instance_types" {
  description = "Graviton: about 20% cheaper than x86 for the same work."
  type        = list(string)
  default     = ["t4g.medium"]
}
