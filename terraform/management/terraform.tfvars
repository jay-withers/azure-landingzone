environment = "dev"
location    = "northeurope"
workload    = "mgmt"

log_retention_days = 30

# About $8/month at the ceiling, inside the monthly budget. Normal use peaks near 0.005.
daily_quota_gb = 0.1

tags = {
  owner = "jay"
}
