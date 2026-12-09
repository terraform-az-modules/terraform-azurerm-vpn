##-----------------------------------------------------------------------------
## Resource Group, VNet, Subnet selection & Random Resources
##-----------------------------------------------------------------------------
module "labels" {
  source          = "terraform-az-modules/tags/azurerm"
  version         = "1.0.2"
  name            = var.name
  location        = var.location
  environment     = var.environment
  managedby       = var.managedby
  label_order     = var.label_order
  repository      = var.repository
  deployment_mode = var.deployment_mode
  extra_tags      = var.extra_tags
}

##-----------------------------------------------------------------------------
## Public IP for Virtual Network Gateway
##-----------------------------------------------------------------------------
resource "azurerm_public_ip" "pip_gw" {
  count                = var.enable ? 1 : 0
  name                 = var.resource_position_prefix ? format("pip-gw-%s", local.name) : format("%s-pip-gw", local.name)
  location             = var.location
  resource_group_name  = var.resource_group_name
  allocation_method    = var.public_ip_allocation_method
  sku                  = var.public_ip_sku
  ddos_protection_mode = "VirtualNetworkInherited"
  zones                = var.public_ip_zones
  tags                 = module.labels.tags
}

##-----------------------------------------------------------------------------
## Second public IP for the active-active gateway.
## Azure needs one public IP per ip_configuration on an active-active gateway.
##-----------------------------------------------------------------------------
resource "azurerm_public_ip" "pip_gw_aa" {
  count                = var.enable && local.active_active ? 1 : 0
  name                 = var.resource_position_prefix ? format("pip-gw-aa-%s", local.name) : format("%s-pip-gw-aa", local.name)
  location             = var.location
  resource_group_name  = var.resource_group_name
  allocation_method    = var.public_ip_allocation_method
  sku                  = var.public_ip_sku
  ddos_protection_mode = "VirtualNetworkInherited"
  zones                = var.public_ip_zones
  tags                 = module.labels.tags
}

##-----------------------------------------------------------------------------
## Virtual Network Gateway
##-----------------------------------------------------------------------------
resource "azurerm_virtual_network_gateway" "vpngw" {
  count               = var.enable && (var.vpn_ad || var.sts_vpn) ? 1 : 0
  name                = var.resource_position_prefix ? format("vpngw-%s", local.name) : format("%s-vpngw", local.name)
  location            = var.location
  resource_group_name = var.resource_group_name
  type                = var.gateway_type
  vpn_type            = var.vpn_type
  sku                 = var.sku
  active_active       = local.active_active
  bgp_enabled         = local.non_basic_sku ? var.enable_bgp : false
  generation          = var.vpn_gw_generation

  ip_configuration {
    name                          = var.ip_configuration_name
    public_ip_address_id          = azurerm_public_ip.pip_gw[0].id
    private_ip_address_allocation = "Dynamic"
    subnet_id                     = var.subnet_id
  }

  dynamic "ip_configuration" {
    for_each = local.active_active ? [true] : []
    content {
      name                          = var.aa_ip_configuration_name
      public_ip_address_id          = azurerm_public_ip.pip_gw_aa[0].id
      private_ip_address_allocation = "Dynamic"
      subnet_id                     = var.subnet_id
    }
  }
  # aad vpn users check if vpn supports user group ,and individual users ,how to assign user acces to each
  dynamic "vpn_client_configuration" {
    for_each = var.vpn_client_configuration != null ? [var.vpn_client_configuration] : []

    iterator = vpn
    content {
      address_space        = [vpn.value.address_space]
      aad_tenant           = vpn.value.aad_tenant
      aad_audience         = vpn.value.aad_audience
      aad_issuer           = vpn.value.aad_issuer
      vpn_auth_types       = vpn.value.vpn_auth_types
      vpn_client_protocols = vpn.value.vpn_client_protocols
    }
  }
  tags = module.labels.tags
}

##-----------------------------------------------------------------------------
## Virtual Network Gateway
## Following resource will deploy virtual network gateway with certificate.
##-----------------------------------------------------------------------------
resource "azurerm_virtual_network_gateway" "vpngw2" {
  count               = var.enable && var.certification_enable ? 1 : 0
  name                = var.resource_position_prefix ? format("vpngw-%s", local.name) : format("%s-vpngw", local.name)
  location            = var.location
  resource_group_name = var.resource_group_name
  type                = var.gateway_type
  vpn_type            = var.vpn_type
  sku                 = var.sku
  active_active       = local.active_active
  bgp_enabled         = local.non_basic_sku ? var.enable_bgp : false
  generation          = var.vpn_gw_generation

  ip_configuration {
    name                          = var.ip_configuration_name
    public_ip_address_id          = azurerm_public_ip.pip_gw[0].id
    private_ip_address_allocation = "Dynamic"
    subnet_id                     = var.subnet_id
  }

  dynamic "ip_configuration" {
    for_each = local.active_active ? [true] : []
    content {
      name                          = var.aa_ip_configuration_name
      public_ip_address_id          = azurerm_public_ip.pip_gw_aa[0].id
      private_ip_address_allocation = "Dynamic"
      subnet_id                     = var.subnet_id
    }
  }

  dynamic "vpn_client_configuration" {
    for_each = var.vpn_client_configuration_c != null ? [var.vpn_client_configuration_c] : []
    iterator = vpnc
    content {
      address_space = [vpnc.value.address_space]
      root_certificate {
        name             = var.root_certificate_name
        public_cert_data = vpnc.value.certificate
      }
      vpn_client_protocols = vpnc.value.vpn_client_protocols
    }
  }
  tags = module.labels.tags
}

##-----------------------------------------------------------------------------
## Local Network Gateway
##-----------------------------------------------------------------------------
resource "azurerm_local_network_gateway" "localgw" {
  count               = var.enable ? length(var.local_networks) : 0
  name                = "localgw-${var.local_networks[count.index].local_gw_name}"
  location            = var.location
  resource_group_name = var.resource_group_name
  gateway_address     = var.local_networks[count.index].local_gateway_address
  address_space       = var.local_networks[count.index].local_address_space

  dynamic "bgp_settings" {
    for_each = count.index < length(var.local_bgp_settings) ? [var.local_bgp_settings[count.index]] : []
    content {
      asn                 = bgp_settings.value.asn_number
      bgp_peering_address = bgp_settings.value.peering_address
      peer_weight         = bgp_settings.value.peer_weight
    }
  }
  tags = module.labels.tags
}

##-----------------------------------------------------------------------------
## Virtual Network Gateway Connection
##-----------------------------------------------------------------------------
resource "azurerm_virtual_network_gateway_connection" "az-hub-onprem" {
  count                           = local.gateway_enabled ? (var.gateway_connection_type == "ExpressRoute" ? 1 : length(var.local_networks)) : 0
  name                            = var.gateway_connection_type == "ExpressRoute" ? "localgw-expressroute-connection" : "localgw-connection-${var.local_networks[count.index].local_gw_name}"
  location                        = var.location
  resource_group_name             = var.resource_group_name
  type                            = var.gateway_connection_type
  virtual_network_gateway_id      = local.gateway_id
  local_network_gateway_id        = var.gateway_connection_type != "ExpressRoute" ? azurerm_local_network_gateway.localgw[count.index].id : null
  express_route_circuit_id        = var.gateway_connection_type == "ExpressRoute" ? var.express_route_circuit_id : null
  peer_virtual_network_gateway_id = var.gateway_connection_type == "Vnet2Vnet" ? var.peer_virtual_network_gateway_id : null
  shared_key                      = var.gateway_connection_type != "ExpressRoute" ? var.local_networks[count.index].shared_key : null
  connection_protocol             = var.gateway_connection_type == "IPsec" && contains(["VpnGw1", "VpnGw2", "VpnGw3", "VpnGw1AZ", "VpnGw2AZ", "VpnGw3AZ"], var.sku) ? var.gateway_connection_protocol : null

  dynamic "ipsec_policy" {
    for_each = var.local_networks_ipsec_policy != null ? [true] : []
    content {
      dh_group         = var.local_networks_ipsec_policy.dh_group
      ike_encryption   = var.local_networks_ipsec_policy.ike_encryption
      ike_integrity    = var.local_networks_ipsec_policy.ike_integrity
      ipsec_encryption = var.local_networks_ipsec_policy.ipsec_encryption
      ipsec_integrity  = var.local_networks_ipsec_policy.ipsec_integrity
      pfs_group        = var.local_networks_ipsec_policy.pfs_group
      sa_datasize      = var.local_networks_ipsec_policy.sa_datasize
      sa_lifetime      = var.local_networks_ipsec_policy.sa_lifetime
    }
  }
  tags = module.labels.tags
}

##-----------------------------------------------------------------------------
## Following resource will deploy diagnostic setting for virtual network gateway.
##-----------------------------------------------------------------------------
resource "azurerm_monitor_diagnostic_setting" "main" {
  count                          = local.gateway_enabled && var.diagnostic_setting_enable ? 1 : 0
  name                           = var.resource_position_prefix ? format("vpngw-diagnostic-log-%s", local.name) : format("%s-vpngw-diagnostic-log", local.name)
  target_resource_id             = local.gateway_id
  storage_account_id             = var.storage_account_id
  eventhub_name                  = var.eventhub_name
  eventhub_authorization_rule_id = var.eventhub_authorization_rule_id
  log_analytics_workspace_id     = var.log_analytics_workspace_id
  log_analytics_destination_type = var.log_analytics_destination_type

  dynamic "enabled_log" {
    for_each = var.log_category_vpngw
    content {
      category = enabled_log.value
    }
  }

  dynamic "enabled_metric" {
    for_each = var.metric_enabled ? ["AllMetrics"] : []
    content {
      category = "AllMetrics"
    }
  }
  lifecycle {
    ignore_changes = [log_analytics_destination_type]
  }
}

##-----------------------------------------------------------------------------
## Following resource will deploy diagnostic setting for public ip.
##-----------------------------------------------------------------------------
resource "azurerm_monitor_diagnostic_setting" "pip_gw" {
  count                          = var.enable && var.diagnostic_setting_enable ? 1 : 0
  name                           = var.resource_position_prefix ? format("pip-gw-diagnostic-log-%s", local.name) : format("%s-pip-gw-diagnostic-log", local.name)
  target_resource_id             = azurerm_public_ip.pip_gw[0].id
  storage_account_id             = var.storage_account_id
  eventhub_name                  = var.eventhub_name
  eventhub_authorization_rule_id = var.eventhub_authorization_rule_id
  log_analytics_workspace_id     = var.log_analytics_workspace_id
  log_analytics_destination_type = var.log_analytics_destination_type
  dynamic "enabled_log" {
    for_each = var.log_category_pip
    content {
      category = enabled_log.value
    }
  }

  dynamic "enabled_metric" {
    for_each = var.metric_enabled ? ["AllMetrics"] : []
    content {
      category = "AllMetrics"
    }
  }
  lifecycle {
    ignore_changes = [log_analytics_destination_type]
  }
}

##-----------------------------------------------------------------------------
## Following resource will deploy diagnostic setting for the second public IP
## of an active-active gateway.
##-----------------------------------------------------------------------------
resource "azurerm_monitor_diagnostic_setting" "pip_gw_aa" {
  count                          = var.enable && var.diagnostic_setting_enable && local.active_active ? 1 : 0
  name                           = var.resource_position_prefix ? format("pip-gw-aa-diagnostic-log-%s", local.name) : format("%s-pip-gw-aa-diagnostic-log", local.name)
  target_resource_id             = azurerm_public_ip.pip_gw_aa[0].id
  storage_account_id             = var.storage_account_id
  eventhub_name                  = var.eventhub_name
  eventhub_authorization_rule_id = var.eventhub_authorization_rule_id
  log_analytics_workspace_id     = var.log_analytics_workspace_id
  log_analytics_destination_type = var.log_analytics_destination_type
  dynamic "enabled_log" {
    for_each = var.log_category_pip
    content {
      category = enabled_log.value
    }
  }

  dynamic "enabled_metric" {
    for_each = var.metric_enabled ? ["AllMetrics"] : []
    content {
      category = "AllMetrics"
    }
  }
  lifecycle {
    ignore_changes = [log_analytics_destination_type]
  }
}
