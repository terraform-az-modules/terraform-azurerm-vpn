##-----------------------------------------------------------------------------
## Standard interfaces (Azure module standard items 3 to 5).
## These sit next to the older flags (diagnostic_setting_enable,
## log_analytics_workspace_id, ...), which keep working until the next major.
## All of them target the virtual network gateway, so they need vpn_ad,
## sts_vpn or certification_enable.
##-----------------------------------------------------------------------------

##-----------------------------------------------------------------------------
## Management lock on the virtual network gateway
##-----------------------------------------------------------------------------
resource "azurerm_management_lock" "this" {
  count      = local.gateway_enabled && var.lock != null ? 1 : 0
  name       = coalesce(var.lock.name, "lock-${var.lock.kind}")
  scope      = local.gateway_id
  lock_level = var.lock.kind
  notes      = var.lock.kind == "CanNotDelete" ? "Cannot delete the resource or its child resources." : "Cannot delete or modify the resource or its child resources."

  depends_on = [
    azurerm_role_assignment.this,
    azurerm_monitor_diagnostic_setting.this,
    azurerm_virtual_network_gateway_connection.az-hub-onprem,
  ]
}

##-----------------------------------------------------------------------------
## Azure RBAC role assignments on the virtual network gateway
##-----------------------------------------------------------------------------
resource "azurerm_role_assignment" "this" {
  for_each = local.gateway_enabled ? var.role_assignments : {}

  scope                                  = local.gateway_id
  principal_id                           = each.value.principal_id
  role_definition_id                     = strcontains(lower(each.value.role_definition_id_or_name), lower(local.role_definition_resource_substring)) ? each.value.role_definition_id_or_name : null
  role_definition_name                   = strcontains(lower(each.value.role_definition_id_or_name), lower(local.role_definition_resource_substring)) ? null : each.value.role_definition_id_or_name
  condition                              = each.value.condition
  condition_version                      = each.value.condition_version
  description                            = each.value.description
  delegated_managed_identity_resource_id = each.value.delegated_managed_identity_resource_id
  principal_type                         = each.value.principal_type
  skip_service_principal_aad_check       = each.value.skip_service_principal_aad_check
}

##-----------------------------------------------------------------------------
## Diagnostic settings on the virtual network gateway (any number, any destination)
##-----------------------------------------------------------------------------
resource "azurerm_monitor_diagnostic_setting" "this" {
  for_each = local.gateway_enabled ? var.diagnostic_settings : {}

  name                           = coalesce(each.value.name, var.resource_position_prefix ? format("diag-%s-vpngw-%s", each.key, local.name) : format("%s-vpngw-diag-%s", local.name, each.key))
  target_resource_id             = local.gateway_id
  log_analytics_workspace_id     = each.value.workspace_resource_id
  log_analytics_destination_type = each.value.workspace_resource_id != null ? each.value.log_analytics_destination_type : null
  storage_account_id             = each.value.storage_account_resource_id
  eventhub_authorization_rule_id = each.value.event_hub_authorization_rule_resource_id
  eventhub_name                  = each.value.event_hub_name
  partner_solution_id            = each.value.marketplace_partner_resource_id

  dynamic "enabled_log" {
    for_each = each.value.log_categories
    content {
      category = enabled_log.value
    }
  }

  dynamic "enabled_log" {
    for_each = each.value.log_groups
    content {
      category_group = enabled_log.value
    }
  }

  dynamic "enabled_metric" {
    for_each = each.value.metric_categories
    content {
      category = enabled_metric.value
    }
  }
}
