environment       = "dev"
allowed_locations = ["westeurope", "northeurope"]
location          = "northeurope"

# Must match management's workload, or the workspace lookup won't resolve.
management_workload = "mgmt"

monthly_budget = 150

# No budget is created while this is empty.
budget_alert_emails = ["withersj888@outlook.com"]

# Must match management's alert_emails, or the action group lookup won't resolve.
alert_emails = ["withersj888@outlook.com"]
