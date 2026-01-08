output "nat_gateway_id" {
  description = "ID of the NAT Gateway"
  value       = var.create_nat_gateway ? aws_nat_gateway.main[0].id : null
}

output "nat_gateway_public_ip" {
  description = "Public IP address of the NAT Gateway"
  value       = var.create_nat_gateway ? aws_eip.nat[0].public_ip : null
}

output "elastic_ip_id" {
  description = "ID of the Elastic IP"
  value       = var.create_nat_gateway ? aws_eip.nat[0].id : null
}

output "nat_gateway_network_interface_id" {
  description = "Network interface ID of the NAT Gateway"
  value       = var.create_nat_gateway ? aws_nat_gateway.main[0].network_interface_id : null
}
