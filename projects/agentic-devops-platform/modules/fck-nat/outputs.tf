output "eni_id" {
  description = "Route target. Step 2b (GWLB) points the inspected traffic here."
  value       = aws_network_interface.nat.id
}

output "public_ip" {
  description = "Every outbound connection from the cluster comes from this IP (useful for allow-lists)."
  value       = aws_eip.nat.public_ip
}

output "security_group_id" {
  value = aws_security_group.nat.id
}
