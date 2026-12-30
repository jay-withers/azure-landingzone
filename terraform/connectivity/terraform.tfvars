environment = "dev"
location    = "northeurope"
workload    = "hub"

vnet_address_space = "10.0.0.0/22"

# Off. Turn on per session with -var: a month of it costs far more than the budget.
firewall_enabled = false

# Basic is a third of Standard's hourly rate, for an extra public IP and subnet.
firewall_sku_tier = "Basic"

tags = {
  owner = "jay"
}
