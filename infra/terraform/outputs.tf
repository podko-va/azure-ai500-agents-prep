# Feed these into config.env / scripts/apply-data-plane.sh
output "resource_group" { value = azurerm_resource_group.rg.name }
output "foundry" { value = azurerm_cognitive_account.foundry.name }
output "project" { value = azapi_resource.project.name }
output "project_endpoint" { value = "https://${azurerm_cognitive_account.foundry.custom_subdomain_name}.services.ai.azure.com/api/projects/${azapi_resource.project.name}" }
output "search" { value = azurerm_search_service.search.name }
output "key_vault" { value = azurerm_key_vault.kv.name }
output "load_test" { value = azurerm_load_test.lt.name }
output "app_insights_connection_string" {
  value     = azurerm_application_insights.appi.connection_string
  sensitive = true
}
