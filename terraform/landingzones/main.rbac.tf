# principal_type is set on every assignment: looking a just-created identity up
# in Entra fails intermittently.

# The boundary: Contributor can't grant roles, so it can't widen its own access.
resource "azurerm_role_assignment" "contributor" {
  for_each = var.landing_zones

  scope                = module.resource_group[each.key].resource_id
  role_definition_name = "Contributor"
  principal_id         = azurerm_user_assigned_identity.lz[each.key].principal_id
  principal_type       = "ServicePrincipal"
}

# Opt-in. RBAC Administrator, not User Access Administrator: it can't assign
# Owner or UAA, so the boundary can't be escaped.
resource "azurerm_role_assignment" "rbac_administrator" {
  for_each = local.rbac_admin_grants

  scope                = module.resource_group[each.key].resource_id
  role_definition_name = "Role Based Access Control Administrator"
  principal_id         = azurerm_user_assigned_identity.lz[each.key].principal_id
  principal_type       = "ServicePrincipal"
}

# Cross-boundary grants on the hub, vended per resource.

# Not Network Contributor, which also allows editing subnets and NSGs: these
# five actions are all a spoke-side peering needs.
resource "azurerm_role_definition" "vnet_peering" {
  name        = "Virtual Network Peering (${var.hub_workload}-${var.environment})"
  scope       = data.azurerm_subscription.current.id
  description = "Establish and remove peerings on the hub VNet. No subnet or NSG rights."

  permissions {
    actions = [
      "Microsoft.Network/virtualNetworks/read",
      "Microsoft.Network/virtualNetworks/peer/action",
      "Microsoft.Network/virtualNetworks/virtualNetworkPeerings/read",
      "Microsoft.Network/virtualNetworks/virtualNetworkPeerings/write",
      "Microsoft.Network/virtualNetworks/virtualNetworkPeerings/delete",
    ]
    not_actions = []
  }

  assignable_scopes = [data.azurerm_virtual_network.hub.id]
}

# Without this the peering stays Initiated rather than Connected.
resource "azurerm_role_assignment" "hub_peering" {
  for_each = local.peering_grants

  scope              = data.azurerm_virtual_network.hub.id
  role_definition_id = azurerm_role_definition.vnet_peering.role_definition_resource_id
  principal_id       = azurerm_user_assigned_identity.lz[each.key].principal_id
  principal_type     = "ServicePrincipal"
}

# Per zone, so a landing zone can link only to the zones it was granted.
resource "azurerm_role_assignment" "dns_zone_contributor" {
  for_each = local.dns_zone_grants

  scope                = each.value.zone_id
  role_definition_name = "Private DNS Zone Contributor"
  principal_id         = azurerm_user_assigned_identity.lz[each.value.landing_zone].principal_id
  principal_type       = "ServicePrincipal"
}

# Log Analytics Contributor is the narrowest built-in role with workspaces/read
# and sharedKeys/action, which a diagnostic setting destination needs.
resource "azurerm_role_assignment" "log_analytics_contributor" {
  for_each = local.log_analytics_contributor_grants

  scope                = data.azurerm_log_analytics_workspace.management.id
  role_definition_name = "Log Analytics Contributor"
  principal_id         = azurerm_user_assigned_identity.lz[each.key].principal_id
  principal_type       = "ServicePrincipal"
}
