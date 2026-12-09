locals {
  # The storage account's unique part is the first four characters of the
  # subscription ID, not a random string: names are global, and this keeps the
  # name the same if local state is lost. landingzones' state_names must match.
  name_unique = substr(data.azurerm_client_config.current.subscription_id, 0, 4)

  names = {
    for key, store in var.state_stores : key => {
      resource_group  = substr("rg-${store.workload}-${var.environment}", 0, 90)
      storage_account = substr(lower("st${store.workload}${var.environment}${local.name_unique}"), 0, 24)
    }
  }
}
