data "azurerm_subscription" "current" {}

# The cross-component contract in practice. Rather than hardcode "log-mgmt-dev",
# locals.naming.tf rebuilds management's names from its workload with the same
# formulas management names them by.
# Resolves the management workspace by its deterministic name instead of reading
# management's state. The lookup is identical whether state is local or remote, and
# whether the two components are applied by hand or by separate pipelines — which
# is why this is a data source and not terraform_remote_state.
#
# Consequence: management must be applied first, and this fails with a clear
# "not found" if it has not been.
data "azurerm_log_analytics_workspace" "management" {
  name                = local.management_names.log_analytics_workspace
  resource_group_name = local.management_names.resource_group
}

# Same lookup, for the shared action group management creates when its own
# alert_emails is non-empty. Count-gated on this component's own alert_emails so
# plan doesn't fail with "not found" for someone who hasn't opted into alerting at
# all — see main.alerts.tf.
data "azurerm_monitor_action_group" "management" {
  count = length(var.alert_emails) > 0 ? 1 : 0

  name                = local.management_names.monitor_action_group
  resource_group_name = local.management_names.resource_group
}
