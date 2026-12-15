environment = "dev"
location    = "northeurope"

tags = {
  owner = "jay"
}

state_stores = {
  platform = {
    workload = "tfstate"
    blob_contributors = [
      {
        object_id      = "eef251e7-aeaa-4ba7-b025-9f22eb21f6fb" # Jay Withers (Entra user)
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
        object_id      = "eef251e7-aeaa-4ba7-b025-9f22eb21f6fb" # Jay Withers (Entra user)
        principal_type = "User"
      },
    ]
  }
}

pipeline_identity = {
  subject = "repo:jay-withers@288264678/azure-landingzone@1324447022:environment:apply"
}
