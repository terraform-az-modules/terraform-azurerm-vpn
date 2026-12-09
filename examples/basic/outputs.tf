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
