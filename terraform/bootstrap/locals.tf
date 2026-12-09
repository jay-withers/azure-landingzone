locals {
  # governance's require-tag policy is a Deny: drop this and every resource
  # group creation fails.
  tags = merge({
    environment = var.environment
    component   = "bootstrap"
    managed-by  = "terraform"
  }, var.tags)

  blob_contributors = merge([
    for store_key, store in var.state_stores : {
      for p in store.blob_contributors : "${store_key}--${p.object_id}" => merge(p, {
        store = store_key
      })
    }
  ]...)
}
