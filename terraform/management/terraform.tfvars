environment = "dev"
location    = "northeurope"
workload    = "mgmt"

log_retention_days = 30

# 1 GB/day is roughly $2.80/day at the ceiling, well under the monthly credit.
daily_quota_gb = 1

tags = {
  owner = "jay"
}

alert_emails = ["withersj888@outlook.com"]
