output "zone_id" {
  description = "Hosted zone ID, used by projects to add their records"
  value       = aws_route53_zone.this.zone_id
}

output "name_servers" {
  description = "Must match the name servers on the domain registration"
  value       = aws_route53_zone.this.name_servers
}
