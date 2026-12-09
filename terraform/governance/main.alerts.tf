resource "azurerm_monitor_activity_log_alert" "service_health" {
  count = length(var.alert_emails) > 0 ? 1 : 0

  name                = "alert-servicehealth-${var.environment}"
  resource_group_name = local.management_names.resource_group
  location            = "global"
  scopes              = [data.azurerm_subscription.current.id]
  description         = "Azure incidents, maintenance, security advisories and action-required notices affecting this subscription."

  criteria {
    category = "ServiceHealth"

    service_health {
      events = ["Incident", "Maintenance", "ActionRequired", "Security"]
    }
  }

  action {
    action_group_id = data.azurerm_monitor_action_group.management[0].id
  }
}

# A Deny blocks the resource operation, which surfaces under Administrative
# with an Error level, not under the "Policy" category.
resource "azurerm_monitor_activity_log_alert" "admin_failures" {
  count = length(var.alert_emails) > 0 ? 1 : 0

  name                = "alert-adminfailures-${var.environment}"
  resource_group_name = local.management_names.resource_group
  location            = "global"
  scopes              = [data.azurerm_subscription.current.id]
  description         = "Any failed administrative operation at subscription scope — most often a Deny-effect policy blocking a deploy."

  criteria {
    category = "Administrative"
    level    = "Error"
  }

  action {
    action_group_id = data.azurerm_monitor_action_group.management[0].id
  }
}

# One alert per operation, since an activity log alert matches one
# operation_name. No caller filter: an email per change is the point.
resource "azurerm_monitor_activity_log_alert" "privilege_change" {
  for_each = length(var.alert_emails) > 0 ? local.privilege_change_operations : {}

  name                = "alert-${each.key}-${var.environment}"
  resource_group_name = local.management_names.resource_group
  location            = "global"
  scopes              = [data.azurerm_subscription.current.id]
  description         = "${each.value} succeeded or was attempted anywhere in the subscription."

  criteria {
    category       = "Administrative"
    operation_name = each.value
  }

  action {
    action_group_id = data.azurerm_monitor_action_group.management[0].id
  }
}
