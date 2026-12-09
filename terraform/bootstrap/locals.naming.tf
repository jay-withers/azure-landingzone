locals {
  # Resource names, written out rather than taken from the archived
  # Azure/naming/azurerm registry module. Each is that module's formula (0.4.4,
  # no prefix), so every name is byte-identical to the one the module gave:
  # `<abbreviation>-<workload>-<environment>` cut to the type's length limit, and
  # for the storage account `st<workload><environment><unique>`, lowercased and
  # cut to 24. The module's join of two parts always holds a "-", so its
  # `compact` never dropped anything and is left out.
  #
  # <unique> is the module's `unique-seed` behaviour: the first four characters
  # of the subscription ID, never a random string. Storage account names are
  # global, and seeding keeps the name deterministic: losing this component's
  # local state never produces a different account, the literal in every
  # backend.tf stays valid, and landingzones reproduces it with the same seed.
  # Change nothing here without changing landingzones' state_names to match.
  name_unique = substr(data.azurerm_client_config.current.subscription_id, 0, 4)

  names = {
    for key, store in var.state_stores : key => {
      resource_group  = substr("rg-${store.workload}-${var.environment}", 0, 90)
      storage_account = substr(lower("st${store.workload}${var.environment}${local.name_unique}"), 0, 24)
    }
  }
}
