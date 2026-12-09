mock_provider "azurerm" {}

variables {
  name                = "app"
  environment         = "test"
  resource_group_name = "rg-app-test"
  subnet_id           = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-app-test/providers/Microsoft.Network/virtualNetworks/vnet-app-test/subnets/GatewaySubnet"
}

run "defaults" {
  command = plan

  assert {
    condition     = length(azurerm_public_ip.pip_gw) == 1
    error_message = "The gateway public IP is created by default."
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
    condition     = length(azurerm_monitor_diagnostic_setting.main) == 0 && length(azurerm_monitor_diagnostic_setting.pip_gw) == 0
    error_message = "Diagnostic settings are off by default."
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
}

run "bgp_enabled" {
  command = plan

  variables {
    vpn_ad     = true
    enable_bgp = true
    vpn_client_configuration = {
      address_space        = "172.16.200.0/24"
      vpn_client_protocols = ["OpenVPN"]
      vpn_auth_types       = ["AAD"]
      aad_tenant           = "https://login.microsoftonline.com/00000000-0000-0000-0000-000000000000"
      aad_audience         = "41b23e61-6c1e-4545-b367-cd054e0ed4b4"
      aad_issuer           = "https://sts.windows.net/00000000-0000-0000-0000-000000000000/"
    }
  }

  assert {
    condition     = azurerm_virtual_network_gateway.vpngw[0].bgp_enabled == true
    error_message = "enable_bgp sets bgp_enabled on a non-Basic gateway."
  }

  assert {
    condition     = length(azurerm_virtual_network_gateway.vpngw[0].vpn_client_configuration) == 1
    error_message = "vpn_client_configuration adds the AAD client configuration."
  }
}

run "bgp_off_on_basic_sku" {
  command = plan

  variables {
    sts_vpn    = true
    enable_bgp = true
    vpn_gw_sku = "Basic"
  }

  assert {
    condition     = azurerm_virtual_network_gateway.vpngw[0].bgp_enabled == false
    error_message = "BGP stays off on a Basic gateway."
  }
}

run "certificate_active_active" {
  command = plan

  variables {
    certification_enable = true
    enable_active_active = true
    vpn_client_configuration_c = {
      address_space        = "172.16.201.0/24"
      vpn_client_protocols = ["OpenVPN", "IkeV2"]
      certificate          = "MIIC5jCCAc6gAwIBAgIIUeUhLYf6UNw"
    }
  }

  assert {
    condition     = length(azurerm_virtual_network_gateway.vpngw2) == 1 && length(azurerm_virtual_network_gateway.vpngw) == 0
    error_message = "certification_enable creates the certificate gateway only."
  }

  assert {
    condition     = length(azurerm_virtual_network_gateway.vpngw2[0].ip_configuration) == 2
    error_message = "Active-active adds a second ip_configuration."
  }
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

run "disabled" {
  command = plan

  variables {
    enable  = false
    sts_vpn = true
    local_networks = [{
      local_gw_name         = "onpremise"
      local_gateway_address = "203.0.113.10"
      local_address_space   = ["10.100.0.0/16"]
      shared_key            = "placeholder-shared-key"
    }]
  }

  assert {
    condition     = length(azurerm_public_ip.pip_gw) == 0 && length(azurerm_virtual_network_gateway.vpngw) == 0 && length(azurerm_virtual_network_gateway.vpngw2) == 0
    error_message = "enable = false creates no gateway or public IP."
  }

  assert {
    condition     = length(azurerm_local_network_gateway.localgw) == 0 && length(azurerm_virtual_network_gateway_connection.az-hub-onprem) == 0
    error_message = "enable = false creates no local gateway or connection."
  }
}
