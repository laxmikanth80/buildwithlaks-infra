variable "alias" {
  description = "Friendly name, without the alias/ prefix."
  type        = string
}

variable "description" {
  type = string
}

variable "rotation_period_in_days" {
  description = "How often KMS creates new key material (90 to 2560 days)."
  type        = number
  default     = 90

  validation {
    condition     = var.rotation_period_in_days >= 90 && var.rotation_period_in_days <= 2560
    error_message = "KMS allows a rotation period of 90 to 2560 days."
  }
}
