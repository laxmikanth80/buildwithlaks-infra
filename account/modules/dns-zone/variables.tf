variable "domain" {
  description = "Domain name of the hosted zone"
  type        = string
}

variable "zone_comment" {
  description = "Comment on the hosted zone (must match AWS, or plan shows a change)"
  type        = string
}

variable "caa_issuers" {
  description = "Certificate authorities allowed to issue certificates for this domain"
  type        = list(string)
}
