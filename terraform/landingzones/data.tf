data "azurerm_subscription" "current" {}

data "azurerm_virtual_network" "hub" {
  name                = local.hub_names.virtual_network
  resource_group_name = local.hub_names.resource_group
}

# Discovered, so the hub stays the single source of truth for which zones exist.
data "azurerm_resources" "hub_dns_zones" {
  resource_group_name = local.hub_names.resource_group
  type                = "Microsoft.Network/privateDnsZones"
}

data "azurerm_log_analytics_workspace" "management" {
  name                = local.management_names.log_analytics_workspace
  resource_group_name = local.management_names.resource_group
}

# Fails with "not found" until bootstrap has been applied.
data "azurerm_storage_account" "state" {
  name                = local.state_names.storage_account
  resource_group_name = local.state_names.resource_group
}
