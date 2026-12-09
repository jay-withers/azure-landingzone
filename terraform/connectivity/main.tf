module "resource_group" {
  source = "git::https://github.com/Azure/terraform-azurerm-avm-res-resources-resourcegroup.git?ref=4c7e926d9aa11000d7c31a6b4c26100371b2ac62" # v0.5.0

  # Off: each apply stamps its time into the telemetry deployment, so every
  # plan (and the nightly drift check) would show a change forever.
  enable_telemetry = false

  name     = local.names.resource_group
  location = var.location
  tags     = local.tags
}
