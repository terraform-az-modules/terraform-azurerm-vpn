##-----------------------------------------------------------------------------
## Outputs
##-----------------------------------------------------------------------------
output "resource_id" {
  value       = local.gateway_id
  description = "The ID of the virtual network gateway, or null when no gateway is created."
}

output "name" {
  value       = local.gateway_name
  description = "The name of the virtual network gateway, or null when no gateway is created."
}

output "resource" {
  value       = one(concat(azurerm_virtual_network_gateway.vpngw, azurerm_virtual_network_gateway.vpngw2))
  description = "The whole virtual network gateway object. Sensitive because the provider marks `vpn_client_configuration.radius_server_secret` as sensitive."
  sensitive   = true
}

output "vpn_gw_id" {
  value       = local.gateway_id
  description = "The ID of the active Virtual Network Gateway. Same value as `resource_id`."
}

output "public_ip_ids" {
  value       = concat(azurerm_public_ip.pip_gw[*].id, azurerm_public_ip.pip_gw_aa[*].id)
  description = "IDs of the gateway public IPs: the primary one, then the active-active one when enabled."
}

output "local_network_gw_id" {
  value       = try(azurerm_local_network_gateway.localgw[0].id, null)
  description = "The ID of the Local Network Gateway."
}

output "local_network_gw_connection_id" {
  value       = try(azurerm_virtual_network_gateway_connection.az-hub-onprem[0].id, null)
  description = "The ID of the Virtual Network Gateway Connection."
}
