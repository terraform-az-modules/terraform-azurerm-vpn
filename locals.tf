##-----------------------------------------------------------------------------
## Locals
##-----------------------------------------------------------------------------
locals {
  name = var.custom_name != null ? var.custom_name : module.labels.id

  # One gateway at most: vpngw (vpn_ad or sts_vpn) or vpngw2 (certification_enable).
  gateway_enabled = var.enable && (var.vpn_ad || var.sts_vpn || var.certification_enable)
  gateway_id      = one(concat(azurerm_virtual_network_gateway.vpngw[*].id, azurerm_virtual_network_gateway.vpngw2[*].id))
  gateway_name    = one(concat(azurerm_virtual_network_gateway.vpngw[*].name, azurerm_virtual_network_gateway.vpngw2[*].name))

  # `sku` is the SKU the gateway gets; `vpn_gw_sku` is deprecated and only kept so a
  # caller who set it to Basic still gets BGP and active-active turned off.
  non_basic_sku = var.sku != "Basic" && var.vpn_gw_sku != "Basic"
  active_active = local.non_basic_sku && var.enable_active_active

  role_definition_resource_substring = "/providers/Microsoft.Authorization/roleDefinitions"
}
