provider "azurerm" {
  features {}
}

data "azurerm_client_config" "current" {}

locals {
  name        = "app"
  environment = "test"
  location    = "canadacentral"
}

##-----------------------------------------------------------------------------
## Resource Group module call
##-----------------------------------------------------------------------------
module "resource_group" {
  source      = "terraform-az-modules/resource-group/azurerm"
  version     = "1.0.4"
  name        = local.name
  environment = local.environment
  label_order = ["name", "environment", "location"]
  location    = local.location
}

##-----------------------------------------------------------------------------
## Virtual Network and GatewaySubnet
##-----------------------------------------------------------------------------
module "vnet" {
  source              = "terraform-az-modules/vnet/azurerm"
  version             = "1.0.4"
  name                = local.name
  environment         = local.environment
  resource_group_name = module.resource_group.resource_group_name
  location            = module.resource_group.resource_group_location
  address_spaces      = ["10.0.0.0/16"]
}

module "subnet" {
  source               = "terraform-az-modules/subnet/azurerm"
  version              = "1.0.4"
  environment          = local.environment
  resource_group_name  = module.resource_group.resource_group_name
  location             = module.resource_group.resource_group_location
  virtual_network_name = module.vnet.vnet_name
  subnets = [{
    name            = "GatewaySubnet"
    subnet_prefixes = ["10.0.1.0/24"]
  }]
}

##-----------------------------------------------------------------------------
## Log Analytics workspace for the gateway's diagnostic settings
##-----------------------------------------------------------------------------
module "log-analytics" {
  source                      = "terraform-az-modules/log-analytics/azurerm"
  version                     = "2.1.1"
  name                        = local.name
  environment                 = local.environment
  label_order                 = ["name", "environment", "location"]
  log_analytics_workspace_sku = "PerGB2018"
  resource_group_name         = module.resource_group.resource_group_name
  location                    = module.resource_group.resource_group_location
}

##-----------------------------------------------------------------------------
## VPN module call: active-active site-to-site gateway with BGP, a custom
## IPsec policy, diagnostic settings, a role assignment and a delete lock.
##-----------------------------------------------------------------------------
module "vpn" {
  source              = "../../"
  name                = local.name
  environment         = local.environment
  location            = module.resource_group.resource_group_location
  resource_group_name = module.resource_group.resource_group_name
  subnet_id           = module.subnet.subnet_ids["GatewaySubnet"]

  sts_vpn                     = true
  sku                         = "VpnGw2"
  vpn_gw_generation           = "Generation2"
  enable_active_active        = true
  enable_bgp                  = true
  gateway_connection_protocol = "IKEv2"

  local_networks = [
    {
      local_gw_name         = "app-test-onpremise"
      local_gateway_address = "203.0.113.10" # documentation range (RFC 5737): use your VPN device's public IP
      local_address_space   = ["192.168.0.0/16"]
      shared_key            = "replace-with-your-shared-key" # placeholder: pass a real key from a secret store
    },
  ]
  local_bgp_settings = [
    {
      asn_number      = 65010
      peering_address = "192.168.0.254"
      peer_weight     = 0
    },
  ]
  local_networks_ipsec_policy = {
    dh_group         = "ECP384"
    ike_encryption   = "AES256"
    ike_integrity    = "SHA256"
    ipsec_encryption = "AES256"
    ipsec_integrity  = "SHA256"
    pfs_group        = "ECP384"
    sa_datasize      = null
    sa_lifetime      = 3600
  }

  diagnostic_settings = {
    law = {
      workspace_resource_id = module.log-analytics.workspace_id
    }
  }

  role_assignments = {
    reader = {
      role_definition_id_or_name = "Reader"
      principal_id               = data.azurerm_client_config.current.object_id
    }
  }

  lock = {
    kind = "CanNotDelete"
  }
}
