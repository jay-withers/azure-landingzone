data "azurerm_subscription" "current" {}

# By name rather than remote state; management must be applied first.
data "azurerm_log_analytics_workspace" "management" {
  name                = local.management_names.log_analytics_workspace
  resource_group_name = local.management_names.resource_group
}

# Count-gated on alert_emails, so plan doesn't fail for someone without alerting.
data "azurerm_monitor_action_group" "management" {
  count = length(var.alert_emails) > 0 ? 1 : 0

  name                = local.management_names.monitor_action_group
  resource_group_name = local.management_names.resource_group
}
