# DeployIfNotExists is the only effect that can add a diagnostic setting after
# the fact. AKS isn't covered by the allLogs initiative and sets its own.
#
# Subscription-scoped on purpose: the diagnosticSettings action is checked on
# the target resource, not the workspace, so a narrower scope silently does
# nothing elsewhere.

resource "azurerm_subscription_policy_assignment" "diag_all_logs" {
  name                 = "diag-alllogs-${var.environment}"
  subscription_id      = data.azurerm_subscription.current.id
  policy_definition_id = "/providers/Microsoft.Authorization/policySetDefinitions/0884adba-2312-4468-abeb-5422caed1038"
  display_name         = "Enable allLogs category group diagnostic settings to Log Analytics"
  description          = "Deploys a diagnostic setting streaming the allLogs category group to the management workspace, for every resource type the initiative supports."
  location             = var.location

  identity {
    type = "SystemAssigned"
  }

  parameters = jsonencode({
    logAnalytics = { value = data.azurerm_log_analytics_workspace.management.id }
  })
}

resource "azurerm_role_assignment" "diag_all_logs" {
  scope                = data.azurerm_subscription.current.id
  role_definition_name = "Log Analytics Contributor"
  principal_id         = azurerm_subscription_policy_assignment.diag_all_logs.identity[0].principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_subscription_policy_remediation" "diag_all_logs" {
  name                 = "diag-alllogs-${var.environment}"
  subscription_id      = data.azurerm_subscription.current.id
  policy_assignment_id = azurerm_subscription_policy_assignment.diag_all_logs.id

  depends_on = [azurerm_role_assignment.diag_all_logs]
}
