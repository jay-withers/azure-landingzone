# The cross-component contract in practice — same technique as
# governance/data.tf's worked example: rebuild management's names from its
# workload (locals.naming.tf) rather than hardcode one, then look the resource up.
# Only looked up while the firewall alerts below actually need it. Note this
# means management must have been applied with a non-empty alert_emails before
# the firewall is enabled here — same "not found until the dependency has been
# applied" contract every other cross-component lookup in this repo already has.
data "azurerm_monitor_action_group" "management" {
  count = var.firewall_enabled ? 1 : 0

  name                = local.management_names.monitor_action_group
  resource_group_name = local.management_names.resource_group
}
