locals {
  # Same formulas as management/locals.naming.tf: change one and change the other.
  management_name_suffix = "${var.management_workload}-${var.environment}"

  management_names = {
    log_analytics_workspace = substr("log-${local.management_name_suffix}", 0, 63)
    monitor_action_group    = substr("mag-${local.management_name_suffix}", 0, 260)
    resource_group          = substr("rg-${local.management_name_suffix}", 0, 90)
  }
}
