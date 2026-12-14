terraform {
  required_version = ">= 1.6"
  required_providers {
    azurerm = { source = "hashicorp/azurerm", version = "~> 4.40" }
    azapi   = { source = "azure/azapi", version = "~> 2.5" }
  }
  # Remote state (recommended, so state is not on a laptop):
  # backend "azurerm" {
  #   resource_group_name  = "rg-tfstate"
  #   storage_account_name = "sttfstateagentlab"
  #   container_name       = "tfstate"
  #   key                  = "agentlab-dev.tfstate"
  #   use_azuread_auth     = true
  # }
}

provider "azurerm" {
  features {
    cognitive_account { purge_soft_delete_on_destroy = true }
    key_vault { purge_soft_delete_on_destroy = false }
  }
  storage_use_azuread = true
}

provider "azapi" {}
