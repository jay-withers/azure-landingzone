environment = "dev"
location    = "northeurope"

# Must match connectivity's workload, or the hub lookups won't resolve.
hub_workload = "hub"

# Must match management's workload, or the workspace lookup won't resolve.
management_workload = "mgmt"

landing_zones = {
  # rbac_administrator: the cluster creates its own role assignments.
  aks = {
    github_repo        = "jay-withers/terraform-root-aks"
    rbac_administrator = true
    peer_to_hub        = true

    # `dev` for terraform-deploy.yml; `main` for cd-dev-power, which runs
    # outside any environment.
    federated_subjects = {
      "pull-request"    = "repo:jay-withers/terraform-root-aks:pull_request"
      "main"            = "repo:jay-withers/terraform-root-aks:ref:refs/heads/main"
      "environment-dev" = "repo:jay-withers/terraform-root-aks:environment:dev"
    }

    # Empty would grant every hub zone. Without the blob zone (Loki) its plans
    # fail reading it.
    linkable_dns_zones = ["privatelink.vaultcore.azure.net", "privatelink.blob.core.windows.net"]

    log_analytics_contributor = true
  }
}

tags = {
  owner = "jay"
}
