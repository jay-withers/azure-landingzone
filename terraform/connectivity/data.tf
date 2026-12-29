# Only while the firewall alerts need it. management must be applied first.
data "azurerm_monitor_action_group" "management" {
  count = var.firewall_enabled ? 1 : 0

  name                = local.management_names.monitor_action_group
  resource_group_name = local.management_names.resource_group
}
