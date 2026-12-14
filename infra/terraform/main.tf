data "azurerm_client_config" "me" {}

locals {
  n    = "${var.prefix}-${var.env}"
  tags = { project = var.prefix, env = var.env, managed_by = "terraform" }
  # people who get data-plane roles: the runner + an optional group
  humans = compact([data.azurerm_client_config.me.object_id, var.developer_group_object_id])
}

resource "azurerm_resource_group" "rg" {
  name     = "rg-${local.n}"
  location = var.location
  tags     = local.tags
}

# ---------- base ----------
resource "azurerm_storage_account" "st" {
  name                            = "st${var.prefix}${var.env}01"
  resource_group_name             = azurerm_resource_group.rg.name
  location                        = azurerm_resource_group.rg.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false
  tags                            = local.tags
}

resource "azurerm_storage_container" "docs" {
  name               = "source-docs"
  storage_account_id = azurerm_storage_account.st.id
}

resource "azurerm_key_vault" "kv" {
  name                       = "kv-${local.n}-01"
  resource_group_name        = azurerm_resource_group.rg.name
  location                   = azurerm_resource_group.rg.location
  tenant_id                  = data.azurerm_client_config.me.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  purge_protection_enabled   = false
  tags                       = local.tags
}

resource "azurerm_log_analytics_workspace" "log" {
  name                = "log-${local.n}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  retention_in_days   = 30
  tags                = local.tags
}

resource "azurerm_application_insights" "appi" {
  name                = "appi-${local.n}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  workspace_id        = azurerm_log_analytics_workspace.log.id
  application_type    = "web"
  tags                = local.tags
}

# ---------- Foundry ----------
resource "azurerm_cognitive_account" "foundry" {
  name                       = "aif-${local.n}-01"
  resource_group_name        = azurerm_resource_group.rg.name
  location                   = azurerm_resource_group.rg.location
  kind                       = "AIServices"
  sku_name                   = "S0"
  custom_subdomain_name      = "aif-${local.n}-01"
  project_management_enabled = true
  local_auth_enabled         = false # Entra ID only, no keys
  identity { type = "SystemAssigned" }
  tags = local.tags
}

# Foundry project: azapi, so we don't depend on how new the azurerm resource is
resource "azapi_resource" "project" {
  type      = "Microsoft.CognitiveServices/accounts/projects@2025-06-01"
  name      = "proj-${local.n}"
  parent_id = azurerm_cognitive_account.foundry.id
  location  = azurerm_resource_group.rg.location
  identity { type = "SystemAssigned" }
  body = {
    properties = {
      displayName = "proj-${local.n}"
      description = "AI-500 lab project"
    }
  }
  response_export_values = ["identity.principalId"]
}

resource "azurerm_cognitive_deployment" "chat" {
  name                 = var.chat_model.name
  cognitive_account_id = azurerm_cognitive_account.foundry.id
  model {
    format  = "OpenAI"
    name    = var.chat_model.name
    version = var.chat_model.version
  }
  sku {
    name     = "GlobalStandard"
    capacity = var.chat_model.capacity
  }
}

resource "azurerm_cognitive_deployment" "embed" {
  name                 = var.embed_model.name
  cognitive_account_id = azurerm_cognitive_account.foundry.id
  model {
    format  = "OpenAI"
    name    = var.embed_model.name
    version = var.embed_model.version
  }
  sku {
    name     = "GlobalStandard"
    capacity = var.embed_model.capacity
  }
  depends_on = [azurerm_cognitive_deployment.chat] # one deployment at a time avoids 409s
}

# ---------- AI Search ----------
resource "azurerm_search_service" "search" {
  name                         = "srch-${local.n}-01"
  resource_group_name          = azurerm_resource_group.rg.name
  location                     = azurerm_resource_group.rg.location
  sku                          = "basic"
  replica_count                = 1
  partition_count              = 1
  semantic_search_sku          = "free"
  local_authentication_enabled = true
  authentication_failure_mode  = "http401WithBearerChallenge"
  identity { type = "SystemAssigned" }
  tags = local.tags
}

# ---------- Load testing ----------
resource "azurerm_load_test" "lt" {
  name                = "lt-${local.n}"
  resource_group_name = azurerm_resource_group.rg.name
  location            = azurerm_resource_group.rg.location
  identity { type = "SystemAssigned" }
  tags = local.tags
}

# ---------- Roles (same as commands/00 §6) ----------
locals {
  service_roles = {
    search_to_foundry_openai = { principal = azurerm_search_service.search.identity[0].principal_id, role = "Cognitive Services OpenAI User", scope = azurerm_cognitive_account.foundry.id }
    search_to_foundry_user   = { principal = azurerm_search_service.search.identity[0].principal_id, role = "Cognitive Services User", scope = azurerm_cognitive_account.foundry.id }
    project_to_search_reader = { principal = azapi_resource.project.output.identity.principalId, role = "Search Index Data Reader", scope = azurerm_search_service.search.id }
    loadtest_to_kv_secrets   = { principal = azurerm_load_test.lt.identity[0].principal_id, role = "Key Vault Secrets User", scope = azurerm_key_vault.kv.id }
  }
  human_roles = merge([for h in local.humans : {
    "${h}-foundry-user" = { principal = h, role = "Foundry User", scope = azurerm_cognitive_account.foundry.id }
    "${h}-foundry-pm"   = { principal = h, role = "Foundry Project Manager", scope = azurerm_cognitive_account.foundry.id }
    "${h}-search-svc"   = { principal = h, role = "Search Service Contributor", scope = azurerm_search_service.search.id }
    "${h}-search-write" = { principal = h, role = "Search Index Data Contributor", scope = azurerm_search_service.search.id }
    "${h}-search-read"  = { principal = h, role = "Search Index Data Reader", scope = azurerm_search_service.search.id }
    "${h}-kv-officer"   = { principal = h, role = "Key Vault Secrets Officer", scope = azurerm_key_vault.kv.id }
    "${h}-blob-writer"  = { principal = h, role = "Storage Blob Data Contributor", scope = azurerm_storage_account.st.id }
  }]...)
}

resource "azurerm_role_assignment" "service" {
  for_each             = local.service_roles
  principal_id         = each.value.principal
  principal_type       = "ServicePrincipal"
  role_definition_name = each.value.role
  scope                = each.value.scope
}

resource "azurerm_role_assignment" "human" {
  for_each             = local.human_roles
  principal_id         = each.value.principal
  role_definition_name = each.value.role
  scope                = each.value.scope
}
