locals {
  names = {
    for key, _ in var.landing_zones : key => {
      resource_group         = substr("rg-${key}-${var.environment}", 0, 90)
      user_assigned_identity = substr("uai-${key}-${var.environment}", 0, 128)
    }
  }

  # Other components' names, rebuilt to look their resources up rather than
  # read their state. Same formulas as theirs: change both together.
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

  # Seeded with the subscription ID, as bootstrap/locals.naming.tf does; the
  # two must stay the same.
  state_names = {
    resource_group  = substr("rg-${var.state_workload}-${var.environment}", 0, 90)
    storage_account = substr(lower("st${var.state_workload}${var.environment}${substr(data.azurerm_subscription.current.subscription_id, 0, 4)}"), 0, 24)
  }
}
