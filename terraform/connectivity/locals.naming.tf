locals {
  # Resource names, written out rather than taken from the archived
  # Azure/naming/azurerm registry module. Each is that module's formula (0.4.4,
  # no prefix): `<abbreviation>-<workload>-<environment>`, cut to the type's
  # length limit, so every name is byte-identical to the one the module gave.
  # The module's join of two parts always holds a "-", so its `compact` never
  # dropped anything and is left out.
  #
  # landingzones rebuilds the hub's resource group and VNet names from this
  # workload to look them up (the naming contract in the repo README): change
  # a formula here and change its hub_names with it.
  name_suffix = "${var.workload}-${var.environment}"

  names = {
    firewall               = substr("fw-${local.name_suffix}", 0, 80)
    network_security_group = substr("nsg-${local.name_suffix}", 0, 80)
    public_ip              = substr("pip-${local.name_suffix}", 0, 80)
    resource_group         = substr("rg-${local.name_suffix}", 0, 90)
    route_table            = substr("route-${local.name_suffix}", 0, 80)
    virtual_network        = substr("vnet-${local.name_suffix}", 0, 64)
  }

  # management's, rebuilt from its workload the same way (formulas as in
  # management/locals.naming.tf).
  management_name_suffix = "${var.management_workload}-${var.environment}"

  management_names = {
    monitor_action_group = substr("mag-${local.management_name_suffix}", 0, 260)
    resource_group       = substr("rg-${local.management_name_suffix}", 0, 90)
  }
}
