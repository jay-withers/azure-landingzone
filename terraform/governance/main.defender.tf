# Free tier only; declared so a plan shows anyone switching a paid plan on.
resource "azurerm_security_center_subscription_pricing" "cloud_posture" {
  #checkov:skip=CKV_AZURE_19:Standard tier bills per resource per month against a $150 credit. Foundational CSPM is the free baseline, chosen deliberately.
  tier          = "Free"
  resource_type = "CloudPosture"
}

# Without a contact, alerts go only to subscription owners' Entra mailboxes.
resource "azurerm_security_center_contact" "this" {
  #checkov:skip=CKV_AZURE_20:No phone number. Defender alerts by email, and nobody takes calls for a home lab.
  count = length(var.alert_emails) > 0 ? 1 : 0

  name                = "default"
  email               = join(";", var.alert_emails)
  alert_notifications = true
  alerts_to_admins    = true
}
