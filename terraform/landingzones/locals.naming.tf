locals {
  # Resource names, written out rather than taken from the archived
  # Azure/naming/azurerm registry module. Each is that module's formula (0.4.4,
  # no prefix): `<abbreviation>-<workload>-<environment>`, cut to the type's
  # length limit, so every name is byte-identical to the one the module gave.
  # The module's join of two parts always holds a "-", so its `compact` never
  # dropped anything and is left out.
  #
  # Each landing zone's own names, keyed like var.landing_zones.
  names = {
    for key, _ in var.landing_zones : key => {
      resource_group         = substr("rg-${key}-${var.environment}", 0, 90)
      user_assigned_identity = substr("uai-${key}-${var.environment}", 0, 128)
    }
  }

  # Other components' names, rebuilt from their workloads to look their
  # resources up rather than read their state (the naming contract in the
  # repo README). Same formulas as connectivity's and management's
  # locals.naming.tf: change one and change the other.
  hub_name_suffix = "${var.hub_workload}-${var.environment}"

  hub_names = {
    resource_group  = substr("rg-${local.hub_name_suffix}", 0, 90)
    virtual_network = substr("vnet-${local.hub_name_suffix}", 0, 64)
  }

  management_name_suffix = "${var.management_workload}-${var.environment}"

  management_names = {
    log_analytics_workspace = substr("log-${local.management_name_suffix}", 0, 63)
    resource_group          = substr("rg-${local.management_name_suffix}", 0, 90)
  }

  # bootstrap's landing zone state account. bootstrap gave the module the
  # subscription ID as `unique-seed`, so the account's unique part is its first
  # four characters, not a random string; this is bootstrap/locals.naming.tf's
  # formula, and the two must stay the same.
  state_names = {
    resource_group  = substr("rg-${var.state_workload}-${var.environment}", 0, 90)
    storage_account = substr(lower("st${var.state_workload}${var.environment}${substr(data.azurerm_subscription.current.subscription_id, 0, 4)}"), 0, 24)
  }
}
