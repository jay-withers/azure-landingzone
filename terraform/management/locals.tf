locals {
  # governance's require-tag policy is a Deny: drop this and every resource
  # group creation fails.
  tags = merge({
    environment = var.environment
    component   = "management"
    managed-by  = "terraform"
  }, var.tags)
}
