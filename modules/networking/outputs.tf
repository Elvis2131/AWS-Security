output "locked_default_security_group_ids" {
  description = "Map of VPC name => ID of its locked-down default security group."
  value       = { for name, sg in aws_default_security_group.this : name => sg.id }
}

output "gateway_endpoint_ids" {
  description = "Map of \"<vpc name>/<service>\" => gateway VPC endpoint ID."
  value       = { for key, e in aws_vpc_endpoint.gateway : key => e.id }
}
