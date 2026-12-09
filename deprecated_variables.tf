##-----------------------------------------------------------------------------
## Deprecated variables. They keep working; each one is removed in the next
## major release. Use the input named in the description.
##-----------------------------------------------------------------------------

variable "vpn_gw_sku" {
  type        = string
  default     = "VpnGw1"
  description = "DEPRECATED: use `sku`, which sets the gateway SKU. Only `Basic` has an effect here: it turns off BGP and active-active, as before. Removed in the next major release."
}

variable "diagnostic_setting_enable" {
  type        = bool
  default     = false
  description = "DEPRECATED: use `diagnostic_settings`. Creates one diagnostic setting on the gateway and one on each of its public IPs (two when active-active), sending to `log_analytics_workspace_id`, `storage_account_id` or the event hub inputs below. Removed in the next major release."
}

variable "log_analytics_workspace_id" {
  type        = string
  default     = null
  description = "DEPRECATED: use `diagnostic_settings[*].workspace_resource_id`. Log Analytics workspace for the settings created by `diagnostic_setting_enable`. Removed in the next major release."
}

variable "log_analytics_destination_type" {
  type        = string
  default     = "AzureDiagnostics"
  description = "DEPRECATED: use `diagnostic_settings[*].log_analytics_destination_type`. AzureDiagnostics or Dedicated, for the settings created by `diagnostic_setting_enable`. Removed in the next major release."

  validation {
    condition     = contains(["AzureDiagnostics", "Dedicated"], var.log_analytics_destination_type)
    error_message = "log_analytics_destination_type must be AzureDiagnostics or Dedicated."
  }
}

variable "storage_account_id" {
  type        = string
  default     = null
  description = "DEPRECATED: use `diagnostic_settings[*].storage_account_resource_id`. Storage Account for the settings created by `diagnostic_setting_enable`. Removed in the next major release."
}

variable "eventhub_name" {
  type        = string
  default     = null
  description = "DEPRECATED: use `diagnostic_settings[*].event_hub_name`. Event Hub for the settings created by `diagnostic_setting_enable`. Removed in the next major release."
}

variable "eventhub_authorization_rule_id" {
  type        = string
  default     = null
  description = "DEPRECATED: use `diagnostic_settings[*].event_hub_authorization_rule_resource_id`. Event Hub Namespace Authorization Rule for the settings created by `diagnostic_setting_enable`. Removed in the next major release."
}

variable "metric_enabled" {
  type        = bool
  default     = true
  description = "DEPRECATED: use `diagnostic_settings[*].metric_categories`. Sends AllMetrics in the settings created by `diagnostic_setting_enable`. Removed in the next major release."
}

variable "log_category_vpngw" {
  type        = list(string)
  default     = ["GatewayDiagnosticLog"]
  description = "DEPRECATED: use `diagnostic_settings[*].log_categories`. Log categories of the gateway setting created by `diagnostic_setting_enable`. Removed in the next major release."
}

variable "log_category_pip" {
  type        = list(string)
  default     = ["DDoSProtectionNotifications"]
  description = "DEPRECATED: log categories of the public IP setting created by `diagnostic_setting_enable`. Removed in the next major release."
}
