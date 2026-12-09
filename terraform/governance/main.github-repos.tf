# Drops github-repos' apply identity, now owned by github-repos' own bootstrap,
# from state without destroying it. Delete this file once every state that held
# it has been applied with it.
removed {
  from = azurerm_user_assigned_identity.github_repos_apply

  lifecycle {
    destroy = false
  }
}

removed {
  from = azurerm_federated_identity_credential.github_repos_apply

  lifecycle {
    destroy = false
  }
}

removed {
  from = azurerm_role_assignment.github_repos_apply

  lifecycle {
    destroy = false
  }
}

removed {
  from = azurerm_role_assignment.github_repos_apply_state

  lifecycle {
    destroy = false
  }
}
