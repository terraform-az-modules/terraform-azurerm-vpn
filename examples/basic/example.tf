provider "azurerm" {
  features {}
}

locals {
  name        = "app"
  environment = "test"
  location    = "canadacentral"

  # Placeholder: the ID of an existing subnet named GatewaySubnet. See
  # examples/complete for a gateway with its own virtual network and subnet.
  gateway_subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-network/providers/Microsoft.Network/virtualNetworks/vnet-hub/subnets/GatewaySubnet"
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
## VPN module call: the minimum, one route-based VpnGw1 gateway.
##-----------------------------------------------------------------------------
module "vpn" {
  source              = "../../"
  name                = local.name
  environment         = local.environment
  location            = module.resource_group.resource_group_location
  resource_group_name = module.resource_group.resource_group_name
  subnet_id           = local.gateway_subnet_id
  sts_vpn             = true
}
