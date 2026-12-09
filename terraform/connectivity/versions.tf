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
