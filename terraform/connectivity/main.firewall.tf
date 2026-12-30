# COST. The most expensive thing here: Basic ~$0.40/hr, Standard ~$1.25/hr.
# Basic alone would use the monthly budget in under two days, so it's a
# per-session resource:
#
#   make apply C=connectivity TFARGS='-var firewall_enabled=true'
#   make apply C=connectivity          # back off, policy retained
#
# The policy isn't counted: a single-firewall policy is free, so the rules
# survive the firewall being destroyed.
resource "azurerm_firewall_policy" "this" {
  #checkov:skip=CKV_AZURE_220:Requires firewall_sku_tier = Premium, which the monthly budget cannot fund.
  name                = "afwp-${var.workload}-${var.environment}"
  location            = var.location
  resource_group_name = module.resource_group.name
  sku                 = var.firewall_sku_tier
  tags                = local.tags
}

resource "azurerm_firewall_policy_rule_collection_group" "egress" {
  name               = "egress"
  firewall_policy_id = azurerm_firewall_policy.this.id
  priority           = 500

  application_rule_collection {
    name     = "allowed-fqdns"
    priority = 500
    action   = "Allow"

    rule {
      name              = "https"
      source_addresses  = [var.vnet_address_space]
      destination_fqdns = var.firewall_allowed_fqdns

      protocols {
        type = "Https"
        port = 443
      }
    }
  }

  # Without these nodes fail to register and images never pull.
  network_rule_collection {
    name     = "aks-required"
    priority = 400
    action   = "Allow"

    rule {
      name                  = "dns"
      protocols             = ["UDP"]
      source_addresses      = [var.vnet_address_space]
      destination_addresses = ["*"]
      destination_ports     = ["53"]
    }

    rule {
      name                  = "azure-services"
      protocols             = ["TCP"]
      source_addresses      = [var.vnet_address_space]
      destination_addresses = ["AzureCloud"]
      destination_ports     = ["443", "9000"]
    }
  }
}

resource "azurerm_public_ip" "firewall" {
  count = var.firewall_enabled ? 1 : 0

  name                = "${local.names.public_ip}-afw"
  location            = var.location
  resource_group_name = module.resource_group.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

# Basic mandates a second, management-only NIC and public IP: its hidden cost.
resource "azurerm_public_ip" "firewall_management" {
  count = var.firewall_enabled && local.firewall_management_required ? 1 : 0

  name                = "${local.names.public_ip}-afw-mgmt"
  location            = var.location
  resource_group_name = module.resource_group.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_firewall" "this" {
  count = var.firewall_enabled ? 1 : 0

  name                = local.names.firewall
  location            = var.location
  resource_group_name = module.resource_group.name
  sku_name            = "AZFW_VNet"
  sku_tier            = var.firewall_sku_tier
  firewall_policy_id  = azurerm_firewall_policy.this.id
  tags                = local.tags

  ip_configuration {
    name                 = "primary"
    subnet_id            = local.firewall_subnet_id
    public_ip_address_id = azurerm_public_ip.firewall[0].id
  }

  dynamic "management_ip_configuration" {
    for_each = local.firewall_management_required ? [1] : []

    content {
      name                 = "management"
      subnet_id            = local.firewall_management_subnet_id
      public_ip_address_id = azurerm_public_ip.firewall_management[0].id
    }
  }
}

# Same toggle as the firewall, or with it gone this next hop doesn't exist
# and all spoke egress black-holes.
resource "azurerm_route" "spoke_default_via_firewall" {
  count = var.firewall_enabled ? 1 : 0

  name                   = "default-via-firewall"
  resource_group_name    = module.resource_group.name
  route_table_name       = azurerm_route_table.spoke_egress.name
  address_prefix         = "0.0.0.0/0"
  next_hop_type          = "VirtualAppliance"
  next_hop_in_ip_address = azurerm_firewall.this[0].ip_configuration[0].private_ip_address
}
