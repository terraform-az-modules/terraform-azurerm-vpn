# azurerm validates resource IDs even when mocked, so every resource whose ID
# feeds another resource gets a default ID in real Azure format.
mock_provider "azurerm" {
  mock_resource "azurerm_public_ip" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-app-test/providers/Microsoft.Network/publicIPAddresses/pip-gw-app-test"
    }
  }

  mock_resource "azurerm_virtual_network_gateway" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-app-test/providers/Microsoft.Network/virtualNetworkGateways/vpngw-app-test"
    }
  }

  mock_resource "azurerm_local_network_gateway" {
    defaults = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-app-test/providers/Microsoft.Network/localNetworkGateways/localgw-onpremise"
    }
  }
}

variables {
  name                = "app"
  environment         = "test"
  resource_group_name = "rg-app-test"
  subnet_id           = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-app-test/providers/Microsoft.Network/virtualNetworks/vnet-app-test/subnets/GatewaySubnet"
}

run "defaults" {
  command = plan

  assert {
    condition     = length(azurerm_public_ip.pip_gw) == 1 && length(azurerm_public_ip.pip_gw_aa) == 0
    error_message = "Only the primary gateway public IP is created by default."
  }

  assert {
    condition     = azurerm_public_ip.pip_gw[0].sku == "Standard" && azurerm_public_ip.pip_gw[0].allocation_method == "Static"
    error_message = "The gateway public IP defaults to a Standard, Static SKU."
  }

  assert {
    condition     = length(azurerm_virtual_network_gateway.vpngw) == 0 && length(azurerm_virtual_network_gateway.vpngw2) == 0
    error_message = "No gateway is created unless vpn_ad, sts_vpn or certification_enable is set."
  }

  assert {
    condition     = length(azurerm_virtual_network_gateway_connection.az-hub-onprem) == 0 && length(azurerm_local_network_gateway.localgw) == 0
    error_message = "No local gateway or connection without local_networks."
  }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 0 && length(azurerm_monitor_diagnostic_setting.pip_gw) == 0 && length(azurerm_monitor_diagnostic_setting.pip_gw_aa) == 0 && length(azurerm_monitor_diagnostic_setting.this) == 0
    error_message = "Diagnostic settings are off by default."
  }

  assert {
    condition     = length(azurerm_management_lock.this) == 0 && length(azurerm_role_assignment.this) == 0
    error_message = "No lock or role assignment by default."
  }

  assert {
    condition     = output.resource_id == null && output.name == null && output.vpn_gw_id == null
    error_message = "Gateway outputs are null when no gateway is created."
  }
}

run "site_to_site" {
  command = plan

  variables {
    sts_vpn = true
    local_networks = [{
      local_gw_name         = "onpremise"
      local_gateway_address = "203.0.113.10"
      local_address_space   = ["10.100.0.0/16"]
      shared_key            = "placeholder-shared-key"
    }]
  }

  assert {
    condition     = length(azurerm_virtual_network_gateway.vpngw) == 1 && length(azurerm_virtual_network_gateway.vpngw2) == 0
    error_message = "sts_vpn creates exactly one gateway."
  }

  assert {
    condition     = azurerm_virtual_network_gateway.vpngw[0].bgp_enabled == false && azurerm_virtual_network_gateway.vpngw[0].active_active == false
    error_message = "BGP and active-active are off by default."
  }

  assert {
    condition     = length(azurerm_local_network_gateway.localgw) == 1 && length(azurerm_virtual_network_gateway_connection.az-hub-onprem) == 1
    error_message = "One local network gives one local gateway and one connection."
  }

  assert {
    condition     = azurerm_virtual_network_gateway_connection.az-hub-onprem[0].type == "IPsec"
    error_message = "The connection type defaults to IPsec."
  }

  assert {
    condition     = azurerm_virtual_network_gateway_connection.az-hub-onprem[0].connection_protocol == "IKEv2"
    error_message = "gateway_connection_protocol (default IKEv2) is set on IPsec connections of a VpnGw1 gateway."
  }

  assert {
    condition     = length(azurerm_local_network_gateway.localgw[0].bgp_settings) == 0
    error_message = "No BGP settings on the local gateway without local_bgp_settings."
  }
}

run "connection_protocol_ikev1" {
  command = plan

  variables {
    sts_vpn                     = true
    gateway_connection_protocol = "IKEv1"
    local_networks = [{
      local_gw_name         = "onpremise"
      local_gateway_address = "203.0.113.10"
      local_address_space   = ["10.100.0.0/16"]
      shared_key            = "placeholder-shared-key"
    }]
  }

  assert {
    condition     = azurerm_virtual_network_gateway_connection.az-hub-onprem[0].connection_protocol == "IKEv1"
    error_message = "gateway_connection_protocol reaches the connection."
  }
}

run "connection_protocol_not_set_on_other_skus" {
  command = apply

  variables {
    sts_vpn                     = true
    sku                         = "VpnGw4"
    gateway_connection_protocol = "IKEv1"
    local_networks = [{
      local_gw_name         = "onpremise"
      local_gateway_address = "203.0.113.10"
      local_address_space   = ["10.100.0.0/16"]
      shared_key            = "placeholder-shared-key"
    }]
  }

  assert {
    condition     = azurerm_virtual_network_gateway_connection.az-hub-onprem[0].connection_protocol != "IKEv1"
    error_message = "connection_protocol is only set on VpnGw1 to VpnGw3 (AZ) gateways."
  }
}

run "vpn_ad_with_local_networks" {
  command = plan

  variables {
    vpn_ad = true
    local_networks = [{
      local_gw_name         = "onpremise"
      local_gateway_address = "203.0.113.10"
      local_address_space   = ["10.100.0.0/16"]
      shared_key            = "placeholder-shared-key"
    }]
  }

  assert {
    condition     = length(azurerm_virtual_network_gateway.vpngw) == 1 && length(azurerm_virtual_network_gateway_connection.az-hub-onprem) == 1
    error_message = "vpn_ad with local_networks connects them to the vpn_ad gateway."
  }
}

run "local_networks_without_gateway" {
  command = plan

  variables {
    local_networks = [{
      local_gw_name         = "onpremise"
      local_gateway_address = "203.0.113.10"
      local_address_space   = ["10.100.0.0/16"]
      shared_key            = "placeholder-shared-key"
    }]
  }

  assert {
    condition     = length(azurerm_local_network_gateway.localgw) == 1 && length(azurerm_virtual_network_gateway_connection.az-hub-onprem) == 0
    error_message = "Without a gateway the local gateway is created, but no connection."
  }
}

run "bgp_enabled" {
  command = plan

  variables {
    sts_vpn    = true
    enable_bgp = true
    vpn_client_configuration = {
      address_space        = "172.16.200.0/24"
      vpn_client_protocols = ["OpenVPN"]
      vpn_auth_types       = ["AAD"]
      aad_tenant           = "https://login.microsoftonline.com/00000000-0000-0000-0000-000000000000"
      aad_audience         = "41b23e61-6c1e-4545-b367-cd054e0ed4b4"
      aad_issuer           = "https://sts.windows.net/00000000-0000-0000-0000-000000000000/"
    }
    local_networks = [
      {
        local_gw_name         = "onpremise-a"
        local_gateway_address = "203.0.113.10"
        local_address_space   = ["10.100.0.0/16"]
        shared_key            = "placeholder-shared-key"
      },
      {
        local_gw_name         = "onpremise-b"
        local_gateway_address = "203.0.113.11"
        local_address_space   = ["10.101.0.0/16"]
        shared_key            = "placeholder-shared-key"
      },
    ]
    local_bgp_settings = [{
      asn_number      = 65010
      peering_address = "10.100.0.254"
    }]
  }

  assert {
    condition     = azurerm_virtual_network_gateway.vpngw[0].bgp_enabled == true
    error_message = "enable_bgp sets bgp_enabled on a non-Basic gateway."
  }

  assert {
    condition     = length(azurerm_virtual_network_gateway.vpngw[0].vpn_client_configuration) == 1
    error_message = "vpn_client_configuration adds the AAD client configuration."
  }

  assert {
    condition     = length(azurerm_local_network_gateway.localgw[0].bgp_settings) == 1 && azurerm_local_network_gateway.localgw[0].bgp_settings[0].asn == 65010
    error_message = "local_bgp_settings[0] applies to local_networks[0]."
  }

  assert {
    condition     = length(azurerm_local_network_gateway.localgw[1].bgp_settings) == 0
    error_message = "A local network without a local_bgp_settings entry gets no BGP settings."
  }
}

run "bgp_off_on_basic_sku" {
  command = plan

  variables {
    sts_vpn              = true
    enable_bgp           = true
    enable_active_active = true
    sku                  = "Basic"
  }

  assert {
    condition     = azurerm_virtual_network_gateway.vpngw[0].bgp_enabled == false && azurerm_virtual_network_gateway.vpngw[0].active_active == false
    error_message = "BGP and active-active stay off on a Basic gateway."
  }

  assert {
    condition     = length(azurerm_virtual_network_gateway.vpngw[0].ip_configuration) == 1 && length(azurerm_public_ip.pip_gw_aa) == 0
    error_message = "A Basic gateway gets one ip_configuration and no second public IP."
  }
}

run "bgp_off_on_deprecated_vpn_gw_sku_basic" {
  command = plan

  variables {
    sts_vpn    = true
    enable_bgp = true
    vpn_gw_sku = "Basic"
  }

  assert {
    condition     = azurerm_virtual_network_gateway.vpngw[0].bgp_enabled == false
    error_message = "The deprecated vpn_gw_sku = Basic still turns BGP off."
  }
}

run "certificate_active_active" {
  command = apply

  variables {
    certification_enable       = true
    enable_active_active       = true
    diagnostic_setting_enable  = true
    log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-app-test/providers/Microsoft.OperationalInsights/workspaces/log-app-test"
    vpn_client_configuration_c = {
      address_space        = "172.16.201.0/24"
      vpn_client_protocols = ["OpenVPN", "IkeV2"]
      certificate          = "MIIC5jCCAc6gAwIBAgIIUeUhLYf6UNw"
    }
  }

  override_resource {
    target = azurerm_public_ip.pip_gw_aa
    values = {
      id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-app-test/providers/Microsoft.Network/publicIPAddresses/pip-gw-aa-app-test"
    }
  }

  assert {
    condition     = length(azurerm_virtual_network_gateway.vpngw2) == 1 && length(azurerm_virtual_network_gateway.vpngw) == 0
    error_message = "certification_enable creates the certificate gateway only."
  }

  assert {
    condition     = length(azurerm_virtual_network_gateway.vpngw2[0].ip_configuration) == 2 && length(azurerm_public_ip.pip_gw_aa) == 1
    error_message = "Active-active adds a second ip_configuration and a second public IP."
  }

  assert {
    condition     = azurerm_virtual_network_gateway.vpngw2[0].ip_configuration[0].public_ip_address_id != azurerm_virtual_network_gateway.vpngw2[0].ip_configuration[1].public_ip_address_id
    error_message = "The two ip_configurations of an active-active gateway use different public IPs."
  }

  assert {
    condition     = output.resource_id == azurerm_virtual_network_gateway.vpngw2[0].id && output.name == azurerm_virtual_network_gateway.vpngw2[0].name
    error_message = "resource_id and name point at the certificate gateway."
  }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.pip_gw_aa) == 1 && azurerm_monitor_diagnostic_setting.pip_gw_aa[0].target_resource_id == azurerm_public_ip.pip_gw_aa[0].id
    error_message = "The active-active public IP gets its own diagnostic setting."
  }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.pip_gw) == 1 && azurerm_monitor_diagnostic_setting.pip_gw[0].target_resource_id == azurerm_public_ip.pip_gw[0].id
    error_message = "The primary public IP keeps its diagnostic setting."
  }
}

run "ipsec_connection_without_shared_key_rejected" {
  command = plan

  variables {
    sts_vpn = true
    local_networks = [{
      local_gw_name         = "onpremise"
      local_gateway_address = "203.0.113.10"
      local_address_space   = ["10.100.0.0/16"]
    }]
  }

  expect_failures = [var.local_networks]
}

run "expressroute_connection_without_shared_key_allowed" {
  command = plan

  variables {
    sts_vpn                  = true
    gateway_type             = "ExpressRoute"
    gateway_connection_type  = "ExpressRoute"
    express_route_circuit_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-app-test/providers/Microsoft.Network/expressRouteCircuits/erc-app-test"
    local_networks = [{
      local_gw_name         = "onpremise"
      local_gateway_address = "203.0.113.10"
    }]
  }

  assert {
    condition     = length(azurerm_virtual_network_gateway_connection.az-hub-onprem) == 1
    error_message = "An ExpressRoute connection needs no shared_key."
  }
}

run "certificate_with_sts_vpn_rejected" {
  command = plan

  variables {
    certification_enable = true
    sts_vpn              = true
  }

  expect_failures = [var.certification_enable]
}

run "invalid_sku_rejected" {
  command = plan

  variables {
    sku = "VpnGw9"
  }

  expect_failures = [var.sku]
}

run "diagnostics" {
  command = plan

  variables {
    sts_vpn                    = true
    diagnostic_setting_enable  = true
    log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-app-test/providers/Microsoft.OperationalInsights/workspaces/log-app-test"
  }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 1 && length(azurerm_monitor_diagnostic_setting.pip_gw) == 1
    error_message = "diagnostic_setting_enable adds settings for the gateway and its public IP."
  }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main[0].enabled_metric) == 1
    error_message = "metric_enabled (default true) sends AllMetrics."
  }
}

run "diagnostics_without_gateway" {
  command = plan

  variables {
    diagnostic_setting_enable  = true
    log_analytics_workspace_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-app-test/providers/Microsoft.OperationalInsights/workspaces/log-app-test"
  }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 0 && length(azurerm_monitor_diagnostic_setting.pip_gw) == 1
    error_message = "Without a gateway only the public IP gets a diagnostic setting."
  }
}

run "standard_interfaces" {
  command = plan

  variables {
    sts_vpn = true
    lock = {
      kind = "CanNotDelete"
    }
    role_assignments = {
      by_name = {
        role_definition_id_or_name = "Network Contributor"
        principal_id               = "00000000-0000-0000-0000-000000000001"
      }
      by_id = {
        role_definition_id_or_name = "/providers/Microsoft.Authorization/roleDefinitions/acdd72a7-3385-48ef-bd42-f606fba81ae7"
        principal_id               = "00000000-0000-0000-0000-000000000002"
        principal_type             = "Group"
      }
    }
    diagnostic_settings = {
      law = {
        workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-app-test/providers/Microsoft.OperationalInsights/workspaces/log-app-test"
      }
      storage = {
        storage_account_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-app-test/providers/Microsoft.Storage/storageAccounts/stapptest"
        log_groups                  = []
        log_categories              = ["GatewayDiagnosticLog", "TunnelDiagnosticLog"]
      }
    }
  }

  assert {
    condition     = length(azurerm_management_lock.this) == 1 && azurerm_management_lock.this[0].lock_level == "CanNotDelete" && azurerm_management_lock.this[0].name == "lock-CanNotDelete"
    error_message = "lock adds a CanNotDelete lock with the default name."
  }

  assert {
    condition     = azurerm_role_assignment.this["by_name"].role_definition_name == "Network Contributor"
    error_message = "A role name goes to role_definition_name."
  }

  assert {
    condition     = azurerm_role_assignment.this["by_id"].role_definition_id == "/providers/Microsoft.Authorization/roleDefinitions/acdd72a7-3385-48ef-bd42-f606fba81ae7" && azurerm_role_assignment.this["by_id"].principal_type == "Group"
    error_message = "A role definition ID goes to role_definition_id."
  }

  assert {
    condition     = azurerm_monitor_diagnostic_setting.this["law"].log_analytics_destination_type == "Dedicated" && length(azurerm_monitor_diagnostic_setting.this["law"].enabled_metric) == 1
    error_message = "A workspace diagnostic setting defaults to Dedicated tables, allLogs and AllMetrics."
  }

  assert {
    condition     = length(azurerm_monitor_diagnostic_setting.this["storage"].enabled_log) == 2
    error_message = "A storage diagnostic setting sends the listed log categories."
  }
}

run "interfaces_without_gateway" {
  command = plan

  variables {
    lock = {
      kind = "ReadOnly"
    }
    diagnostic_settings = {
      law = {
        workspace_resource_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-app-test/providers/Microsoft.OperationalInsights/workspaces/log-app-test"
      }
    }
  }

  assert {
    condition     = length(azurerm_management_lock.this) == 0 && length(azurerm_monitor_diagnostic_setting.this) == 0
    error_message = "Gateway interfaces are skipped when no gateway is created."
  }
}

run "diagnostic_setting_without_destination_rejected" {
  command = plan

  variables {
    sts_vpn = true
    diagnostic_settings = {
      empty = {}
    }
  }

  expect_failures = [var.diagnostic_settings]
}

run "disabled" {
  command = plan

  variables {
    enable               = false
    sts_vpn              = true
    enable_active_active = true
    lock = {
      kind = "CanNotDelete"
    }
    local_networks = [{
      local_gw_name         = "onpremise"
      local_gateway_address = "203.0.113.10"
      local_address_space   = ["10.100.0.0/16"]
      shared_key            = "placeholder-shared-key"
    }]
  }

  assert {
    condition     = length(azurerm_public_ip.pip_gw) == 0 && length(azurerm_public_ip.pip_gw_aa) == 0 && length(azurerm_virtual_network_gateway.vpngw) == 0 && length(azurerm_virtual_network_gateway.vpngw2) == 0
    error_message = "enable = false creates no gateway or public IP."
  }

  assert {
    condition     = length(azurerm_local_network_gateway.localgw) == 0 && length(azurerm_virtual_network_gateway_connection.az-hub-onprem) == 0 && length(azurerm_management_lock.this) == 0
    error_message = "enable = false creates no local gateway, connection or lock."
  }
}
