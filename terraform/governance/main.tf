# Subscription-scoped: a management group over exactly one child buys nothing.

resource "azurerm_subscription_policy_assignment" "allowed_locations" {
  name                 = "allowed-locations-${var.environment}"
  subscription_id      = data.azurerm_subscription.current.id
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/e56962a6-4747-49cd-b67b-bf8b01975c4c"
  display_name         = "Allowed locations"
  description          = "Restricts resource deployment to approved regions."

  parameters = jsonencode({
    listOfAllowedLocations = { value = var.allowed_locations }
  })
}

resource "azurerm_subscription_policy_assignment" "require_env_tag" {
  name                 = "require-env-tag-${var.environment}"
  subscription_id      = data.azurerm_subscription.current.id
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/96670d01-0a4d-4649-9c89-2d3abc0a5025"
  display_name         = "Require environment tag on resource groups"
  description          = "Enforces an 'environment' tag on all resource groups."

  parameters = jsonencode({
    tagName = { value = "environment" }
  })
}

resource "azurerm_monitor_diagnostic_setting" "activity_log" {
  name                       = "diag-activity-${var.environment}"
  target_resource_id         = data.azurerm_subscription.current.id
  log_analytics_workspace_id = data.azurerm_log_analytics_workspace.management.id

  # Narrow on purpose: every category is billed per GB against the daily cap.
  enabled_log {
    category = "Administrative"
  }

  enabled_log {
    category = "Policy"
  }

  enabled_log {
    category = "Security"
  }
}

# A budget only notifies; it caps nothing.
resource "azurerm_consumption_budget_subscription" "this" {
  count = length(var.budget_alert_emails) > 0 ? 1 : 0

  name            = "budget-${var.environment}"
  subscription_id = data.azurerm_subscription.current.id
  amount          = var.monthly_budget
  time_grain      = "Monthly"

  time_period {
    start_date = var.budget_start_date
  }

  dynamic "notification" {
    for_each = [50, 80, 100]

    content {
      enabled        = true
      threshold      = notification.value
      operator       = "GreaterThan"
      threshold_type = "Actual"
      contact_emails = var.budget_alert_emails
    }
  }

  notification {
    enabled        = true
    threshold      = 100
    operator       = "GreaterThan"
    threshold_type = "Forecasted"
    contact_emails = var.budget_alert_emails
  }
}

# The budget only sees the monthly total, so a session resource left running
# shows there days late; this sees the first day's step.
resource "azurerm_cost_anomaly_alert" "this" {
  count = length(var.budget_alert_emails) > 0 ? 1 : 0

  name            = "anomaly-${var.environment}"
  display_name    = "Cost anomaly (${var.environment})"
  subscription_id = data.azurerm_subscription.current.id
  email_subject   = "Azure cost anomaly in ${data.azurerm_subscription.current.display_name}"
  email_addresses = var.budget_alert_emails
}

resource "azurerm_subscription_policy_assignment" "baseline" {
  for_each = local.baseline_policies

  name                 = "${each.key}-${var.environment}"
  subscription_id      = data.azurerm_subscription.current.id
  policy_definition_id = "/providers/Microsoft.Authorization/policyDefinitions/${each.value.id}"
  display_name         = each.value.display_name
  description          = "Baseline guardrail (${each.value.effect}): ${each.value.display_name}."

  parameters = jsonencode({
    effect = { value = each.value.effect }
  })
}
