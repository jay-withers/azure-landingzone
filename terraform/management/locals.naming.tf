locals {
  # Resource names, written out rather than taken from the archived
  # Azure/naming/azurerm registry module. Each is that module's formula (0.4.4,
  # no prefix): `<abbreviation>-<workload>-<environment>`, cut to the type's
  # length limit, so every name is byte-identical to the one the module gave.
  # The module's join of two parts always holds a "-", so its `compact` never
  # dropped anything and is left out.
  #
  # governance, connectivity and landingzones rebuild these names from
  # management's workload to look its resources up (the naming contract in the
  # repo README): change a formula here and change theirs with it.
  name_suffix = "${var.workload}-${var.environment}"

  names = {
    log_analytics_workspace = substr("log-${local.name_suffix}", 0, 63)
    monitor_action_group    = substr("mag-${local.name_suffix}", 0, 260)
    resource_group          = substr("rg-${local.name_suffix}", 0, 90)
  }
}
