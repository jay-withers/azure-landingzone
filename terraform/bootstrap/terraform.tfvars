environment = "dev"
location    = "westeurope"

tags = {
  owner = "jay"
}

state_stores = {
  platform = {
    workload = "tfstate"
    blob_contributors = [
      {
        object_id      = "b168eef0-d213-406e-a7f9-7b9198d580da" # Jay Withers (Entra user)
        principal_type = "User"
      },
    ]
  }

  # Break-glass only: workload identities get their own container from
  # landingzones.
  landingzones = {
    workload = "lzstate"
    blob_contributors = [
      {
        object_id      = "b168eef0-d213-406e-a7f9-7b9198d580da" # Jay Withers (Entra user)
        principal_type = "User"
      },
    ]
  }
}

pipeline_identity = {
  subject = "repo:jay-withers@288264678/azure-landingzone@1324447022:environment:apply"
}
