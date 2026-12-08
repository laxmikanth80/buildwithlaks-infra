variable "domain" {
  description = "Apex domain of the site, e.g. buildwithlaks.com (www is added automatically)"
  type        = string
}

variable "content_security_policy" {
  description = "Content-Security-Policy header. Default: everything only from our own domain."
  type        = string
  default     = "default-src 'self'; img-src 'self' data:; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'; upgrade-insecure-requests"
}
