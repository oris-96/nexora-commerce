output "endpoint_ids" {
  description = "Interface endpoint IDs by service"

  value = {
    for key, endpoint in aws_vpc_endpoint.this :
    key => endpoint.id
  }
}

output "endpoint_network_interface_ids" {
  description = "Endpoint network interfaces by service"

  value = {
    for key, endpoint in aws_vpc_endpoint.this :
    key => endpoint.network_interface_ids
  }
}

output "endpoint_dns_entries" {
  description = "Endpoint DNS entries by service"

  value = {
    for key, endpoint in aws_vpc_endpoint.this :
    key => endpoint.dns_entry
  }
}

output "client_security_group_id" {
  description = "Security group for approved endpoint clients"
  value       = aws_security_group.client.id
}

output "endpoint_security_group_id" {
  description = "Security group attached to endpoint interfaces"
  value       = aws_security_group.endpoint.id
}