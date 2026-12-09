module "resource_group" {
  source = "git::https://github.com/Azure/terraform-azurerm-avm-res-resources-resourcegroup.git?ref=4c7e926d9aa11000d7c31a6b4c26100371b2ac62" # v0.5.0

  # Off: each apply stamps its time into the telemetry deployment, a permanent diff.
  enable_telemetry = false

  for_each = var.state_stores

  name     = local.names[each.key].resource_group
  location = var.location
  tags     = local.tags
}

# Two accounts, so no grant on the workload account can ever reach platform
# state. COST, each: cents a month, not hourly, so no toggle. The public
# endpoint stays open (runners have no fixed address); Entra-only auth is the
# boundary.
resource "azurerm_storage_account" "this" {
  for_each = var.state_stores

  #checkov:skip=CKV2_AZURE_1:Customer-managed keys need a Key Vault and its own lifecycle for a few KB of state; Microsoft-managed encryption at rest applies.
  #checkov:skip=CKV2_AZURE_33:No private endpoint — state is written from a laptop and GitHub-hosted runners; Entra-only auth is the boundary.
  #checkov:skip=CKV_AZURE_59:Public network access is required for the same reason; shared keys are disabled so the endpoint accepts Entra tokens only.
  #checkov:skip=CKV_AZURE_35:Default-deny network rules would lock out GitHub-hosted runners, which have no fixed IP range.
  #checkov:skip=CKV_AZURE_206:LRS rather than GRS — state is versioned and soft-deleted, and a region outage in a home lab is not worth the doubled cost.
  #checkov:skip=CKV_AZURE_33:Queue service is unused; the account holds blobs only.
  #checkov:skip=CKV2_AZURE_40:Shared key access is disabled (shared_access_key_enabled = false); the check does not read it.
  #checkov:skip=CKV2_AZURE_41:No SAS tokens are issued — shared keys are disabled, so account SAS cannot be signed.
  name                     = local.names[each.key].storage_account
  location                 = var.location
  resource_group_name      = module.resource_group[each.key].name
  account_tier             = "Standard"
  account_kind             = "StorageV2"
  account_replication_type = "LRS"

  min_tls_version                 = "TLS1_2"
  https_traffic_only_enabled      = true
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true
  allow_nested_items_to_be_public = false

  blob_properties {
    versioning_enabled = true

    delete_retention_policy {
      days = 30
    }

    container_delete_retention_policy {
      days = 30
    }
  }

  tags = local.tags

  lifecycle {
    prevent_destroy = true
  }
}

# Through ARM (storage_account_id), which works with shared keys disabled.
resource "azurerm_storage_container" "tfstate" {
  #checkov:skip=CKV2_AZURE_21:Blob read logging would land in Log Analytics against the daily cap on every plan; versioning covers the recovery case.
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.this["platform"].id
  container_access_type = "private"

  lifecycle {
    prevent_destroy = true
  }
}

# prevent_destroy only guards against Terraform; the lock also stops a portal
# click or `az group delete`.
resource "azurerm_management_lock" "state" {
  for_each = azurerm_storage_account.this

  name       = "lock-${each.value.name}"
  scope      = each.value.id
  lock_level = "CanNotDelete"
  notes      = "Holds Terraform state. Deleting it orphans every resource that state tracks."
}

# Owner grants no blob data access and shared keys are off, so state access is
# this role or nothing. Account-wide: admins and the platform pipeline only.
resource "azurerm_role_assignment" "state_blob_contributor" {
  for_each = local.blob_contributors

  scope                = azurerm_storage_account.this[each.value.store].id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = each.value.object_id
  principal_type       = each.value.principal_type
}
