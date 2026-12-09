locals {
  # governance's require-tag policy is a Deny: drop this and every resource
  # group creation fails.
  tags = merge({
    environment = var.environment
    component   = "connectivity"
    managed-by  = "terraform"
  }, var.tags)

  # Basic mandates a management NIC on its own subnet; Standard and Premium do not.
  firewall_management_required = var.firewall_sku_tier == "Basic"

  # The gateway subnet slot is deliberately unused.
  firewall_subnet_prefix            = cidrsubnet(var.vnet_address_space, 4, 0)
  firewall_management_subnet_prefix = cidrsubnet(var.vnet_address_space, 4, 1)
  privatelink_subnet_prefix         = cidrsubnet(var.vnet_address_space, 2, 1)

  # Unconditional: making subnets follow the firewall toggle would mutate the
  # VNet on every toggle, for no saving. Azure fixes the firewall subnet names.
  subnets = {
    privatelink = {
      name                              = "snet-privatelink"
      address_prefix                    = local.privatelink_subnet_prefix
      private_endpoint_network_policies = "Disabled"
      network_security_group            = { id = module.nsg_privatelink.resource_id }

      default_outbound_access_enabled = false
    }

    firewall = {
      name                            = "AzureFirewallSubnet"
      address_prefix                  = local.firewall_subnet_prefix
      default_outbound_access_enabled = false
    }

    firewall_management = {
      name                            = "AzureFirewallManagementSubnet"
      address_prefix                  = local.firewall_management_subnet_prefix
      default_outbound_access_enabled = false
    }
  }

  firewall_subnet_id            = one([for k, s in module.vnet.subnets : s.resource_id if k == "firewall"])
  firewall_management_subnet_id = one([for k, s in module.vnet.subnets : s.resource_id if k == "firewall_management"])
  privatelink_subnet_id         = one([for k, s in module.vnet.subnets : s.resource_id if k == "privatelink"])
}
