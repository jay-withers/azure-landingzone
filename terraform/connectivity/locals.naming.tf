locals {
  # landingzones rebuilds the hub's names from this workload: change a formula
  # here and change its hub_names with it.
  name_suffix = "${var.workload}-${var.environment}"

  names = {
    firewall               = substr("fw-${local.name_suffix}", 0, 80)
    network_security_group = substr("nsg-${local.name_suffix}", 0, 80)
    public_ip              = substr("pip-${local.name_suffix}", 0, 80)
    resource_group         = substr("rg-${local.name_suffix}", 0, 90)
    route_table            = substr("route-${local.name_suffix}", 0, 80)
    virtual_network        = substr("vnet-${local.name_suffix}", 0, 64)
  }

  management_name_suffix = "${var.management_workload}-${var.environment}"

  management_names = {
    monitor_action_group = substr("mag-${local.management_name_suffix}", 0, 260)
    resource_group       = substr("rg-${local.management_name_suffix}", 0, 90)
  }
}
