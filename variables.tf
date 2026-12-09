##-----------------------------------------------------------------------------
## Naming convention
##-----------------------------------------------------------------------------
variable "custom_name" {
  type        = string
  default     = null
  description = "Override default naming convention"
}

variable "resource_position_prefix" {
  type        = bool
  default     = true
  description = <<EOT
Controls the placement of the resource type keyword (e.g., "vnet", "ddospp") in the resource name.

- If true, the keyword is prepended: "vnet-core-dev".
- If false, the keyword is appended: "core-dev-vnet".

This helps maintain naming consistency based on organizational preferences.
EOT
}

##-----------------------------------------------------------------------------
## Labels
##-----------------------------------------------------------------------------
variable "repository" {
  type        = string
  default     = "https://github.com/terraform-az-modules/terraform-azure-vpn"
  description = "Terraform current module repo"

  validation {
    condition     = can(regex("^https://", var.repository))
    error_message = "The module-repo value must be a valid Git repo link."
  }
}

variable "environment" {
  type        = string
  default     = null
  description = "Environment (e.g. `prod`, `dev`, `staging`)."
}

variable "label_order" {
  type        = list(string)
  default     = ["name", "environment", "location"]
  description = "The order of labels used to construct resource names or tags. If not specified, defaults to ['name', 'environment', 'location']."
}

variable "managedby" {
  type        = string
  default     = "terraform-az-modules"
  description = "ManagedBy, eg 'terraform-az-modules'."
}

variable "deployment_mode" {
  type        = string
  default     = "terraform"
  description = "Specifies how the infrastructure/resource is deployed"
}

variable "extra_tags" {
  type        = map(string)
  default     = {}
  nullable    = false
  description = "Variable to pass extra tags."
}

variable "enable" {
  type        = bool
  default     = true
  description = "Flag to control the module creation."
}

variable "resource_group_name" {
  type        = string
  default     = null
  description = "The name of an existing resource group to be imported."
}

variable "location" {
  type        = string
  default     = "canadacentral"
  description = "The location/region where the virtual network is created."
}

variable "subnet_id" {
  type        = string
  default     = ""
  description = "The ID of the Subnet where this Network Interface should be located in."
}

variable "name" {
  type        = string
  default     = ""
  description = "Name  (e.g. `app` or `cluster`)."
}

variable "public_ip_allocation_method" {
  type        = string
  default     = "Static"
  description = "Defines the allocation method for the gateway public IPs. Possible values are Static or Dynamic. Defaults to Static."

  validation {
    condition     = contains(["Static", "Dynamic"], var.public_ip_allocation_method)
    error_message = "public_ip_allocation_method must be Static or Dynamic."
  }
}

variable "public_ip_sku" {
  type        = string
  default     = "Standard"
  description = "The SKU of the gateway public IPs. Accepted values are Basic and Standard. Defaults to Standard."

  validation {
    condition     = contains(["Basic", "Standard"], var.public_ip_sku)
    error_message = "public_ip_sku must be Basic or Standard."
  }
}

variable "gateway_type" {
  type        = string
  default     = "Vpn"
  description = "The type of the Virtual Network Gateway. Valid options are Vpn or ExpressRoute"

  validation {
    condition     = contains(["Vpn", "ExpressRoute"], var.gateway_type)
    error_message = "gateway_type must be Vpn or ExpressRoute."
  }
}

variable "vpn_type" {
  type        = string
  default     = "RouteBased"
  description = "The routing type of the Virtual Network Gateway. Valid options are RouteBased or PolicyBased. Defaults to RouteBased"

  validation {
    condition     = contains(["RouteBased", "PolicyBased"], var.vpn_type)
    error_message = "vpn_type must be RouteBased or PolicyBased."
  }
}

variable "vpn_gw_generation" {
  type        = string
  default     = "Generation1"
  description = "The Generation of the Virtual Network gateway. Possible values include Generation1, Generation2 or None"

  validation {
    condition     = contains(["Generation1", "Generation2", "None"], var.vpn_gw_generation)
    error_message = "vpn_gw_generation must be Generation1, Generation2 or None."
  }
}

variable "enable_active_active" {
  type        = bool
  default     = false
  description = "If true, an active-active Virtual Network Gateway is created with a second public IP for the second ip_configuration. Ignored when `sku` is Basic. If false, an active-standby gateway is created. Defaults to false."
}

variable "enable_bgp" {
  type        = bool
  default     = false
  description = "If true, BGP (Border Gateway Protocol) is enabled for this Virtual Network Gateway. Ignored when `sku` is Basic. Defaults to false."
}

variable "vpn_client_configuration" {
  type        = object({ address_space = string, vpn_client_protocols = list(string), aad_tenant = string, aad_audience = string, aad_issuer = string, vpn_auth_types = list(string) })
  default     = null
  description = "Virtual Network Gateway client configuration to accept IPSec point-to-site connections"
}

variable "local_networks_ipsec_policy" {
  type        = map(string)
  default     = null
  description = "IPSec policy for local networks. Only a single policy can be defined for a connection."
}

variable "vpn_client_configuration_c" {
  type        = object({ address_space = string, vpn_client_protocols = list(string), certificate = string })
  default     = null
  description = "Virtual Network Gateway client configuration to accept IPSec point-to-site connections"
}

variable "local_networks" {
  type = list(object({
    local_gw_name         = string
    local_gateway_address = string
    local_address_space   = optional(list(string), [])
    shared_key            = optional(string)
  }))
  default     = []
  nullable    = false
  sensitive   = true
  description = <<EOT
Local networks to connect to the gateway. One local network gateway and one connection is created per entry.
Sensitive because each entry carries the connection's shared key.

- `local_gw_name` - (Required) Name suffix of the local network gateway and its connection.
- `local_gateway_address` - (Required) Public IP address of the on-premises VPN device.
- `local_address_space` - (Optional) Address prefixes of the on-premises network. Default `[]`.
- `shared_key` - (Optional) IPsec shared key of the connection. Required unless `gateway_connection_type` is `ExpressRoute`.
EOT

  validation {
    condition     = var.gateway_connection_type == "ExpressRoute" || alltrue([for n in var.local_networks : try(length(trimspace(n.shared_key)) > 0, false)])
    error_message = "Every local_networks entry needs a non-empty shared_key unless gateway_connection_type is ExpressRoute."
  }
}

variable "local_bgp_settings" {
  type = list(object({
    asn_number      = number
    peering_address = string
    peer_weight     = optional(number)
  }))
  default     = []
  nullable    = false
  description = <<EOT
BGP speaker settings of the local network gateways, by position: entry N applies to `local_networks[N]`.
Local network gateways without an entry get no BGP settings.

- `asn_number` - (Required) BGP ASN of the on-premises device.
- `peering_address` - (Required) BGP peering address of the on-premises device.
- `peer_weight` - (Optional) Weight added to routes learned from this peer.
EOT
}

variable "gateway_connection_type" {
  type        = string
  default     = "IPsec"
  description = "The type of connection. Valid options are IPsec (Site-to-Site), ExpressRoute (ExpressRoute), and Vnet2Vnet (VNet-to-VNet)"

  validation {
    condition     = contains(["IPsec", "ExpressRoute", "Vnet2Vnet"], var.gateway_connection_type)
    error_message = "gateway_connection_type must be IPsec, ExpressRoute or Vnet2Vnet."
  }
}

variable "express_route_circuit_id" {
  type        = string
  default     = null
  description = "The ID of the Express Route Circuit when creating an ExpressRoute connection"
}

variable "peer_virtual_network_gateway_id" {
  type        = string
  default     = null
  description = "The ID of the peer virtual network gateway when creating a VNet-to-VNet connection"
}

variable "gateway_connection_protocol" {
  description = "The IKE protocol version of IPsec connections on VpnGw1 to VpnGw3 and VpnGw1AZ to VpnGw3AZ gateways. Possible values are IKEv2 and IKEv1. IKEv1 is legacy, use it only for on-premises devices without IKEv2. Defaults to IKEv2. Changing it replaces the connection"
  default     = "IKEv2"
  type        = string

  validation {
    condition     = contains(["IKEv1", "IKEv2"], var.gateway_connection_protocol)
    error_message = "gateway_connection_protocol must be IKEv1 or IKEv2."
  }
}

variable "sku" {
  type        = string
  default     = "VpnGw1"
  description = "SKU (size and capacity) of the virtual network gateway, e.g. `VpnGw1`, `VpnGw2AZ` or `ErGw1AZ`. The valid set depends on `gateway_type`, `vpn_type` and `vpn_gw_generation`."

  validation {
    condition = contains([
      "Basic", "Standard", "HighPerformance", "UltraPerformance",
      "VpnGw1", "VpnGw2", "VpnGw3", "VpnGw4", "VpnGw5",
      "VpnGw1AZ", "VpnGw2AZ", "VpnGw3AZ", "VpnGw4AZ", "VpnGw5AZ",
      "ErGw1AZ", "ErGw2AZ", "ErGw3AZ", "ErGwScale",
    ], var.sku)
    error_message = "sku must be a virtual network gateway SKU: Basic, Standard, HighPerformance, UltraPerformance, VpnGw1-5, VpnGw1AZ-5AZ, ErGw1AZ-3AZ or ErGwScale."
  }
}

variable "vpn_ad" {
  type        = bool
  default     = false
  description = "Set to false to prevent the module from creating vpn ad resources."
}

variable "certification_enable" {
  type        = bool
  default     = false
  description = "Set to true to create the gateway with a certificate point-to-site configuration. Cannot be combined with `vpn_ad` or `sts_vpn`, which create a gateway with the same name."

  validation {
    condition     = !(var.certification_enable && (var.vpn_ad || var.sts_vpn))
    error_message = "certification_enable cannot be combined with vpn_ad or sts_vpn: both would create a virtual network gateway with the same name."
  }
}

variable "sts_vpn" {
  type        = bool
  default     = false
  description = "Set to false to prevent the module from creating sts vpn resources."
}

variable "ip_configuration_name" {
  type        = string
  default     = "vnetGatewayConfig"
  description = "Name for the ip_configuration"
}

variable "aa_ip_configuration_name" {
  type        = string
  default     = "vnetGatewayAAConfig"
  description = "Name for the active-active ip_configuration"
}

variable "root_certificate_name" {
  type        = string
  default     = "point-to-site-root-certifciate"
  description = "Name for the root certificate in VPN client configuration"
}

variable "public_ip_zones" {
  description = "Zones for the VPN public IP. Required for *AZ gateway SKUs."
  type        = list(string)
  default     = [] # no zones by default (non-AZ SKUs)
}

##-----------------------------------------------------------------------------
## Standard interfaces (Azure module standard items 3 to 5)
##-----------------------------------------------------------------------------
variable "lock" {
  type = object({
    kind = string
    name = optional(string, null)
  })
  default     = null
  description = <<DESCRIPTION
Management lock on the virtual network gateway. Default `null` (no lock).

- `kind` - (Required) `CanNotDelete` or `ReadOnly`.
- `name` - (Optional) Lock name. Defaults to `lock-<kind>`.
DESCRIPTION

  validation {
    condition     = var.lock == null || contains(["CanNotDelete", "ReadOnly"], try(var.lock.kind, ""))
    error_message = "lock.kind must be CanNotDelete or ReadOnly."
  }
}

variable "role_assignments" {
  type = map(object({
    role_definition_id_or_name             = string
    principal_id                           = string
    description                            = optional(string, null)
    skip_service_principal_aad_check       = optional(bool, false)
    condition                              = optional(string, null)
    condition_version                      = optional(string, null)
    delegated_managed_identity_resource_id = optional(string, null)
    principal_type                         = optional(string, null)
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Azure RBAC role assignments on the virtual network gateway, keyed by any static name.

- `role_definition_id_or_name` - (Required) Role definition ID (`/providers/Microsoft.Authorization/roleDefinitions/...`) or built-in role name, e.g. `Network Contributor`.
- `principal_id` - (Required) Object ID of the user, group or service principal.
- `description` - (Optional) Description of the assignment.
- `skip_service_principal_aad_check` - (Optional) Skip the Entra ID check for a new service principal. Default `false`.
- `condition` - (Optional) ABAC condition.
- `condition_version` - (Optional) Condition version, `2.0`.
- `delegated_managed_identity_resource_id` - (Optional) Delegated managed identity resource ID (cross tenant).
- `principal_type` - (Optional) `User`, `Group` or `ServicePrincipal`.
DESCRIPTION

  validation {
    condition     = alltrue([for k, v in var.role_assignments : v.principal_type == null || contains(["User", "Group", "ServicePrincipal"], coalesce(v.principal_type, "User"))])
    error_message = "role_assignments[*].principal_type must be User, Group or ServicePrincipal."
  }

  validation {
    condition     = alltrue([for k, v in var.role_assignments : v.condition_version == null || v.condition_version == "2.0"])
    error_message = "role_assignments[*].condition_version must be 2.0."
  }
}

variable "diagnostic_settings" {
  type = map(object({
    name                                     = optional(string, null)
    log_categories                           = optional(set(string), [])
    log_groups                               = optional(set(string), ["allLogs"])
    metric_categories                        = optional(set(string), ["AllMetrics"])
    log_analytics_destination_type           = optional(string, "Dedicated")
    workspace_resource_id                    = optional(string, null)
    storage_account_resource_id              = optional(string, null)
    event_hub_authorization_rule_resource_id = optional(string, null)
    event_hub_name                           = optional(string, null)
    marketplace_partner_resource_id          = optional(string, null)
  }))
  default     = {}
  nullable    = false
  description = <<DESCRIPTION
Diagnostic settings for the virtual network gateway, keyed by any static name. Each needs at least one destination.

- `name` - (Optional) Setting name. Defaults to a name built from the key and the module name.
- `log_categories` - (Optional) Log categories, e.g. `GatewayDiagnosticLog`, `TunnelDiagnosticLog`. Default `[]`.
- `log_groups` - (Optional) Log category groups, `allLogs` or `audit`. Default `["allLogs"]`. Set `[]` when using `log_categories`.
- `metric_categories` - (Optional) Metric categories. Default `["AllMetrics"]`.
- `log_analytics_destination_type` - (Optional) `Dedicated` (resource specific tables) or `AzureDiagnostics`. Default `Dedicated`.
- `workspace_resource_id` - (Optional) Log Analytics workspace ID.
- `storage_account_resource_id` - (Optional) Storage account ID.
- `event_hub_authorization_rule_resource_id` - (Optional) Event Hub namespace authorization rule ID.
- `event_hub_name` - (Optional) Event Hub name. Defaults to one per category when unset.
- `marketplace_partner_resource_id` - (Optional) Marketplace partner solution ID.
DESCRIPTION

  validation {
    condition = alltrue([for k, v in var.diagnostic_settings :
      v.workspace_resource_id != null || v.storage_account_resource_id != null || v.event_hub_authorization_rule_resource_id != null || v.marketplace_partner_resource_id != null
    ])
    error_message = "Each diagnostic_settings entry needs a workspace, storage account, event hub or marketplace partner destination."
  }

  validation {
    condition     = alltrue([for k, v in var.diagnostic_settings : contains(["Dedicated", "AzureDiagnostics"], v.log_analytics_destination_type)])
    error_message = "diagnostic_settings[*].log_analytics_destination_type must be Dedicated or AzureDiagnostics."
  }

  validation {
    condition     = alltrue([for k, v in var.diagnostic_settings : alltrue([for g in v.log_groups : contains(["allLogs", "audit"], g)])])
    error_message = "diagnostic_settings[*].log_groups may contain allLogs and audit only."
  }
}
