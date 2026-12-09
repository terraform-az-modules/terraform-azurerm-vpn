provider "azurerm" {
  features {}
}

locals {
  name        = "app"
  environment = "test"
  location    = "canadacentral"
}

##-----------------------------------------------------------------------------
## Resource Group module call
## Resource group in which all resources will be deployed.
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
## Virtual Network module call.
## Virtual Network in which vpn subnet(Gateway Subnet) will be created.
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

##-----------------------------------------------------------------------------
## Subnet module call.
## Name specific subnet for vpn will be created.
##-----------------------------------------------------------------------------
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
## Log Analytics module call.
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
## VPN module call.
## Following module will deploy site to site vpn with ssl certificate in azure infratsructure.
##-----------------------------------------------------------------------------
module "vpn" {
  depends_on                  = [module.vnet]
  source                      = "../../"
  name                        = local.name
  environment                 = local.environment
  sts_vpn                     = true
  resource_group_name         = module.resource_group.resource_group_name
  subnet_id                   = module.subnet.subnet_ids["GatewaySubnet"]
  gateway_type                = "Vpn"
  public_ip_sku               = "Standard"
  public_ip_allocation_method = "Static"
  #### enable diagnostic setting
  diagnostic_setting_enable  = true
  log_analytics_workspace_id = module.log-analytics.workspace_id
  local_networks = [
    {
      local_gw_name         = "app-test-onpremise"
      local_gateway_address = "203.0.113.10" # documentation range (RFC 5737): use your VPN device's public IP
      local_address_space   = ["192.168.0.0/16"]
      shared_key            = "replace-with-your-shared-key" # placeholder: pass a real key from a secret store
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
}
