locals {
  # governance, connectivity and landingzones rebuild these names to look its
  # resources up: change a formula here and change theirs with it.
  name_suffix = "${var.workload}-${var.environment}"

  names = {
    log_analytics_workspace = substr("log-${local.name_suffix}", 0, 63)
    monitor_action_group    = substr("mag-${local.name_suffix}", 0, 260)
    resource_group          = substr("rg-${local.name_suffix}", 0, 90)
  }
}
