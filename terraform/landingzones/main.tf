# A landing zone here is a resource group, not a subscription: the RBAC
# boundary stays, quota isolation doesn't. The workload looks the group up;
# its identity can't create resource groups.
module "resource_group" {
  source = "git::https://github.com/Azure/terraform-azurerm-avm-res-resources-resourcegroup.git?ref=4c7e926d9aa11000d7c31a6b4c26100371b2ac62" # v0.5.0

  # Off: each apply stamps its time into the telemetry deployment, a permanent diff.
  enable_telemetry = false

  for_each = var.landing_zones

  name     = local.names[each.key].resource_group
  location = var.location

  tags = merge(local.tags, {
    landing-zone = each.key
  })
}

# A managed identity, not an app registration: needs no Entra app rights.
resource "azurerm_user_assigned_identity" "lz" {
  for_each = var.landing_zones

  name                = local.names[each.key].user_assigned_identity
  location            = var.location
  resource_group_name = module.resource_group[each.key].name
  tags                = local.tags
}

resource "azurerm_federated_identity_credential" "lz" {
  for_each = local.federated_credentials

  name      = each.key
  parent_id = azurerm_user_assigned_identity.lz[each.value.landing_zone].id

  resource_group_name = module.resource_group[each.value.landing_zone].name
  audience            = ["api://AzureADTokenExchange"]
  issuer              = "https://token.actions.githubusercontent.com"
  subject             = each.value.subject
}
