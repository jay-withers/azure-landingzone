# In bootstrap, which CI never applies, so no pipeline apply can change the
# identity it runs as. Effectively Owner, since governance and landingzones
# assign roles; its credential trusts only the main-only `apply` environment.
resource "azurerm_user_assigned_identity" "pipeline" {
  name                = "uai-azure-landingzone-apply-${var.environment}"
  location            = var.location
  resource_group_name = module.resource_group["platform"].name
  tags                = local.tags
}

resource "azurerm_federated_identity_credential" "pipeline" {
  name                = "azure-landingzone-apply"
  parent_id           = azurerm_user_assigned_identity.pipeline.id
  resource_group_name = module.resource_group["platform"].name
  audience            = ["api://AzureADTokenExchange"]
  issuer              = "https://token.actions.githubusercontent.com"
  subject             = var.pipeline_identity.subject
}

resource "azurerm_role_assignment" "pipeline" {
  for_each = toset(["Contributor", "User Access Administrator"])

  scope                = "/subscriptions/${data.azurerm_client_config.current.subscription_id}"
  role_definition_name = each.key
  principal_id         = azurerm_user_assigned_identity.pipeline.principal_id
  principal_type       = "ServicePrincipal"
}

# Neither role grants blob data access. Platform container only.
resource "azurerm_role_assignment" "pipeline_state" {
  scope                = azurerm_storage_container.tfstate.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.pipeline.principal_id
  principal_type       = "ServicePrincipal"
}
