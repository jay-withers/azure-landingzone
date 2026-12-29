data "azurerm_subscription" "current" {}

# By name rather than remote state; management must be applied first.
data "azurerm_log_analytics_workspace" "management" {
  name                = local.management_names.log_analytics_workspace
  resource_group_name = local.management_names.resource_group
}

data "azurerm_monitor_action_group" "management" {
  name                = local.management_names.monitor_action_group
  resource_group_name = local.management_names.resource_group
}
