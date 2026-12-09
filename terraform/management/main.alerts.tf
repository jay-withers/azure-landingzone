# Every alert in this repo uses this group. It's here because management applies
# first.
resource "azurerm_monitor_action_group" "this" {
  count = length(var.alert_emails) > 0 ? 1 : 0

  name                = local.names.monitor_action_group
  resource_group_name = module.resource_group.name
  short_name          = "alerts"
  tags                = local.tags

  dynamic "email_receiver" {
    for_each = { for idx, email in var.alert_emails : idx => email }

    content {
      name          = "email-${email_receiver.key}"
      email_address = email_receiver.value
    }
  }
}

# The daily cap isn't a metric, only a _LogOperation event, so a log query alert
# is the only way to catch it.
# https://learn.microsoft.com/azure/azure-monitor/logs/daily-cap
resource "azurerm_monitor_scheduled_query_rules_alert_v2" "law_daily_cap" {
  count = length(var.alert_emails) > 0 ? 1 : 0

  name                = "alert-law-dailycap-${var.environment}"
  location            = var.location
  resource_group_name = module.resource_group.name
  tags                = local.tags

  scopes               = [azurerm_log_analytics_workspace.this.id]
  severity             = 1
  evaluation_frequency = "PT15M"
  window_duration      = "PT15M"

  criteria {
    query                   = <<-QUERY
      _LogOperation
      | where Category == "Ingestion"
      | where Detail has "Data collection"
    QUERY
    time_aggregation_method = "Count"
    threshold               = 0
    operator                = "GreaterThan"

    failing_periods {
      minimum_failing_periods_to_trigger_alert = 1
      number_of_evaluation_periods             = 1
    }
  }

  action {
    action_groups = [azurerm_monitor_action_group.this[0].id]
  }
}
