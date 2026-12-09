data "azurerm_subscription" "current" {}

# The hub, located by name rather than by reading connectivity's state — the naming
# contract. See the repo README for why this is a data source and not
# terraform_remote_state.
data "azurerm_virtual_network" "hub" {
  name                = local.hub_names.virtual_network
  resource_group_name = local.hub_names.resource_group
}

# Discovered rather than declared. Listing the zones here would duplicate
# connectivity's private_dns_zones variable and let the two drift; this way the hub
# stays the single source of truth for which zones exist.
data "azurerm_resources" "hub_dns_zones" {
  resource_group_name = local.hub_names.resource_group
  type                = "Microsoft.Network/privateDnsZones"
}

# Located the same way as governance's own lookup of this workspace — see the
# naming contract in the repo README. Only read here to scope the
# log_analytics_contributor grant; nothing in this component writes to it.
data "azurerm_log_analytics_workspace" "management" {
  name                = local.management_names.log_analytics_workspace
  resource_group_name = local.management_names.resource_group
}

# The landing zone state store bootstrap creates, located by name like the hub.
# bootstrap seeds the account name's unique part with the subscription ID
# because storage account names are global; doing the same here (state_names in
# locals.naming.tf) reproduces the exact name. Fails with "not found" until
# bootstrap has been applied.
data "azurerm_storage_account" "state" {
  name                = local.state_names.storage_account
  resource_group_name = local.state_names.resource_group
}
