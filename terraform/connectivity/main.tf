module "resource_group" {
  #checkov:skip=CKV_TF_1:Registry-sourced module pinned to a version constraint; commit-hash pinning does not apply to Terraform Registry sources.
  source  = "Azure/avm-res-resources-resourcegroup/azurerm"
  version = "~> 0.5.0"

  # Off: each apply stamps its time into the telemetry deployment, so every
  # plan (and the nightly drift check) would show a change forever.
  enable_telemetry = false

  name     = local.names.resource_group
  location = var.location
  tags     = local.tags
}
