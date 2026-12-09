locals {
  # management's resource names, rebuilt from its workload rather than read
  # from its state (the naming contract in the repo README). They are the same
  # formulas as management/locals.naming.tf, which in turn are the archived
  # Azure/naming/azurerm module's (0.4.4, no prefix): change one and change the
  # other.
  management_name_suffix = "${var.management_workload}-${var.environment}"

  management_names = {
    log_analytics_workspace = substr("log-${local.management_name_suffix}", 0, 63)
    monitor_action_group    = substr("mag-${local.management_name_suffix}", 0, 260)
    resource_group          = substr("rg-${local.management_name_suffix}", 0, 90)
  }
}
