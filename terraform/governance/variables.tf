variable "environment" {
  type        = string
  description = "Environment label, used in assignment names."
  default     = "dev"
}

variable "allowed_locations" {
  type        = list(string)
  description = "Regions the allowed-locations policy permits."
  default     = ["westeurope", "northeurope"]
}

variable "location" {
  type        = string
  description = "Azure region for the diagnostic-settings policy assignments' managed identities. Governance is otherwise region-agnostic — this exists only because a SystemAssigned identity requires one."
  default     = "northeurope"
}

variable "management_workload" {
  type        = string
  description = "The management component's workload name. Used to locate its Log Analytics workspace — see the naming contract in the repo README."
  default     = "mgmt"
}

variable "monthly_budget" {
  type        = number
  description = "Monthly spend the budget alerts against, in the subscription's billing currency. Set to the Visual Studio credit allowance (150) while that credit lasts. On a pay-as-you-go subscription there is no spending limit behind it, so set it to what you are willing to pay."
  default     = 150
}

variable "budget_start_date" {
  type        = string
  description = "First of a month, RFC3339. Azure rejects a start date before the current month on a new subscription, and one more than three months back on an old one."
  default     = "2026-12-01T00:00:00Z"
}

variable "alert_email_address" {
  type        = string
  description = "Where every alert goes. Not committed, as this repo is public: CI reads it from the TF_VAR_ALERT_EMAIL_ADDRESS secret github-repos sets on the `apply` environment, and a local plan needs TF_VAR_alert_email_address exported."
  sensitive   = true

  validation {
    condition     = can(regex("^[^@\\s]+@[^@\\s]+$", var.alert_email_address))
    error_message = "alert_email_address must be an email address."
  }
}
