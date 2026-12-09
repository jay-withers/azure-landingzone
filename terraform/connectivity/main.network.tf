# Ruleless. Azure's defaults already deny inbound from the internet and allow
# intra-VNet traffic, which is the whole posture a private endpoint subnet wants.
# Note it governs the subnet, not the endpoints in it: private endpoint traffic
# bypasses NSG rules while privateEndpointNetworkPolicies stays disabled.
module "nsg_privatelink" {
  source = "git::https://github.com/Azure/terraform-azurerm-avm-res-network-networksecuritygroup.git?ref=716c5c3f3cb6ee0867a94cce247e03587bb8120f" # v0.7.0

  # Off: each apply stamps its time into the telemetry deployment, so every
  # plan (and the nightly drift check) would show a change forever.
  enable_telemetry = false

  name      = "${local.names.network_security_group}-privatelink"
  location  = var.location
  parent_id = module.resource_group.resource_id
  tags      = local.tags
}

module "vnet" {
  source = "git::https://github.com/Azure/terraform-azurerm-avm-res-network-virtualnetwork.git?ref=874b2d1ce38cd59ca0759d416cb3e174c2543ffb" # v0.23.0

  # Off: each apply stamps its time into the telemetry deployment, so every
  # plan (and the nightly drift check) would show a change forever.
  enable_telemetry = false

  name          = local.names.virtual_network
  location      = var.location
  parent_id     = module.resource_group.resource_id
  address_space = [var.vnet_address_space]
  subnets       = local.subnets
  tags          = local.tags
}

# Spokes associate their subnets to this table to send egress through the hub.
# The default route only exists while the firewall does — see main.firewall.tf.
resource "azurerm_route_table" "spoke_egress" {
  name                = "${local.names.route_table}-spoke"
  location            = var.location
  resource_group_name = module.resource_group.name
  tags                = local.tags
}
