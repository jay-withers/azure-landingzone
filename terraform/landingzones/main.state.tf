# prevent_destroy: deleting the container while the workload's resources still
# exist orphans them. Destroy the workload first, then lift it.
resource "azurerm_storage_container" "lz_state" {
  #checkov:skip=CKV2_AZURE_21:Blob read logging would land in Log Analytics against the daily cap on every plan; versioning on the account covers the recovery case.
  for_each = var.landing_zones

  name                  = each.key
  storage_account_id    = data.azurerm_storage_account.state.id
  container_access_type = "private"

  lifecycle {
    prevent_destroy = true
  }
}

# Contributor, not Reader: plan takes a blob lease to lock state.
resource "azurerm_role_assignment" "state_blob_contributor" {
  for_each = var.landing_zones

  scope                = azurerm_storage_container.lz_state[each.key].id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.lz[each.key].principal_id
  principal_type       = "ServicePrincipal"
}
