# Only while the firewall alerts need it, so management must be applied with
# alert_emails before the firewall is enabled.
data "azurerm_monitor_action_group" "management" {
  count = var.firewall_enabled ? 1 : 0

  name                = local.management_names.monitor_action_group
  resource_group_name = local.management_names.resource_group
}
