terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    # Unused; kept until the apply that destroys the leftover random_string
    # resources has run.
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }

  # No backend: this component creates the state account, and a destroy would
  # delete the state it runs from. Losing it costs an import per resource.
}

provider "azurerm" {
  features {}

  # Shared keys are off, and the provider's post-create poll uses a key unless
  # told otherwise (KeyBasedAuthenticationNotPermitted).
  storage_use_azuread = true
}
