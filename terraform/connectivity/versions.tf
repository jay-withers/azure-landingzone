terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    # Nothing in this root uses random directly: it came in with the Azure/naming
    # module, now replaced by locals.naming.tf. It stays until the plan that
    # destroys that module's leftover random_string resources has been applied,
    # because destroying them needs the provider.
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
    # AVM network modules provision through azapi.
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.0"
    }
  }
}

provider "azurerm" {
  features {}
}
