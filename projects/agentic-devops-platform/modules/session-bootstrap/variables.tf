# ---------- the cluster (from the session/eks unit) ----------
variable "cluster_name" {
  description = "EKS cluster name. Also the Session object's name."
  type        = string
}

variable "cluster_endpoint" {
  description = "EKS API server URL."
  type        = string
}

variable "cluster_certificate_authority_data" {
  description = "Base64 CA certificate of the cluster, as the EKS module outputs it."
  type        = string
}

# ---------- what to install (from live/core/ecr + pinned in the unit) ----------
variable "chart_repository_url" {
  description = "ECR URL of the chart repo, <registry>/adp/charts/session-operator (no oci://)."
  type        = string
}

variable "chart_version" {
  description = "Chart version (= OCI tag) to install. Plain X.Y.Z, as CI publishes it."
  type        = string
  validation {
    condition     = can(regex("^[0-9]+\\.[0-9]+\\.[0-9]+$", var.chart_version))
    error_message = "chart_version must be X.Y.Z, e.g. 0.1.0."
  }
}

variable "image_repository_url" {
  description = "ECR URL of the operator image repo, <registry>/adp/session-operator."
  type        = string
}

variable "image_digest" {
  description = "Image digest to run (from the image job's summary). Pinned: a tag could be re-pointed, a digest can't."
  type        = string
  validation {
    condition     = can(regex("^sha256:[0-9a-f]{64}$", var.image_digest))
    error_message = "image_digest must look like sha256:<64 hex characters>."
  }
}

# ---------- behaviour ----------
variable "namespace" {
  description = "Namespace for the operator. Must stay in the Session's protectedNamespaces (the CRD default includes it)."
  type        = string
  default     = "session-operator-system"
}

variable "drain_timeout_minutes" {
  description = "How long the operator waits for other controllers' finalizers before giving up. Terraform's delete timeout is this + 10 min."
  type        = number
  default     = 15
  validation {
    condition     = var.drain_timeout_minutes >= 1 && var.drain_timeout_minutes <= 60
    error_message = "drain_timeout_minutes must be 1-60 (the CRD allows 1m-1h)."
  }
}

