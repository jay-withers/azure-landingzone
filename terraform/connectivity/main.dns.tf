# In the hub so tearing down a spoke never takes a zone with it. ~$0.50/zone
# a month. Spokes create their own links.
module "private_dns_zones" {
  source = "git::https://github.com/Azure/terraform-azurerm-avm-res-network-privatednszone.git?ref=97ed94c12535fac61c3bad293754ba408b8a8d56" # v0.6.0

  # Off: each apply stamps its time into the telemetry deployment, a permanent diff.
  enable_telemetry = false

  for_each = toset(var.private_dns_zones)

  domain_name = each.value
  location    = var.location
  parent_id   = module.resource_group.resource_id
  tags        = local.tags

  virtual_network_links = {
    hub = {
      name                 = "link-${var.workload}"
      vnetid               = module.vnet.resource_id
      registration_enabled = false
    }
  }
}
