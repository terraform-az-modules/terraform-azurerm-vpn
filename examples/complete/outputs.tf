##-----------------------------------------------------------------------------
## Outputs
##-----------------------------------------------------------------------------
output "resource_id" {
  value       = module.vpn.resource_id
  description = "The ID of the virtual network gateway."
}

output "name" {
  value       = module.vpn.name
  description = "The name of the virtual network gateway."
}

output "public_ip_ids" {
  value       = module.vpn.public_ip_ids
  description = "IDs of the gateway's two public IPs (active-active)."
}

output "local_network_gw_connection_id" {
  value       = module.vpn.local_network_gw_connection_id
  description = "The ID of the Virtual Network Gateway Connection."
}
