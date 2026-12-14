// AI-500 lab — same resources and roles as infra/terraform (Bicep compiles to an ARM template).
// Deploy:   az deployment group create -g rg-agentlab-dev -f infra/bicep/main.bicep -p infra/bicep/main.bicepparam
// See ARM:  az bicep build -f infra/bicep/main.bicep   (writes main.json = plain ARM template)
// Status:   written by hand, NOT compiled yet. Run `az bicep build` first and fix what it reports.

param location string = resourceGroup().location
param prefix string = 'agentlab'
param env string = 'dev'
@description('Object ID of the person or group that gets data-plane roles.')
param humanPrincipalId string
@allowed(['User', 'Group'])
param humanPrincipalType string = 'User'

param chatModel object = { name: 'gpt-5-mini', version: '2025-08-07', capacity: 50 }
param embedModel object = { name: 'text-embedding-3-small', version: '1', capacity: 100 }

var n = '${prefix}-${env}'
var tags = { project: prefix, env: env, managed_by: 'bicep' }

// built-in role IDs (az role definition list --name "<role>" --query "[].name" -o tsv)
var roles = {
  cognitiveServicesOpenAIUser: '5e0bd9bd-7b93-4f28-af87-19fc36ad61bd'
  cognitiveServicesUser: 'a97b65f3-24c7-4388-baec-2e87135dc908'
  foundryUser: '53ca6127-db72-4b80-b1b0-d745d6d5456d'
  foundryProjectManager: 'eadc314b-1a2d-4efa-be10-5d325db5065e'
  searchServiceContributor: '7ca78c08-252a-4471-8644-bb5ff32d4ba0'
  searchIndexDataContributor: '8ebe5a00-799e-43f5-93ac-243d3dce84a7'
  searchIndexDataReader: '1407120a-92aa-4202-b7e9-c0e197c71c8f'
  keyVaultSecretsUser: '4633458b-17de-408a-b874-0445c86b69e6'
  keyVaultSecretsOfficer: 'b86a8fe4-44ce-4948-aee5-eccb2c155cd7'
  storageBlobDataContributor: 'ba92f5b4-2d11-453d-a403-e96b0029c9fe'
}

// ---------- base ----------
resource st 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: 'st${prefix}${env}01'
  location: location
  tags: tags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: { minimumTlsVersion: 'TLS1_2', allowBlobPublicAccess: false }
}

resource blob 'Microsoft.Storage/storageAccounts/blobServices@2023-05-01' = {
  parent: st
  name: 'default'
}

resource docs 'Microsoft.Storage/storageAccounts/blobServices/containers@2023-05-01' = {
  parent: blob
  name: 'source-docs'
}

resource kv 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: 'kv-${n}-01'
  location: location
  tags: tags
  properties: {
    tenantId: subscription().tenantId
    sku: { family: 'A', name: 'standard' }
    enableRbacAuthorization: true
  }
}

resource log 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: 'log-${n}'
  location: location
  tags: tags
  properties: { retentionInDays: 30, sku: { name: 'PerGB2018' } }
}

resource appi 'Microsoft.Insights/components@2020-02-02' = {
  name: 'appi-${n}'
  location: location
  tags: tags
  kind: 'web'
  properties: { Application_Type: 'web', WorkspaceResourceId: log.id }
}

// ---------- Foundry ----------
resource foundry 'Microsoft.CognitiveServices/accounts@2025-06-01' = {
  name: 'aif-${n}-01'
  location: location
  tags: tags
  kind: 'AIServices'
  sku: { name: 'S0' }
  identity: { type: 'SystemAssigned' }
  properties: {
    customSubDomainName: 'aif-${n}-01'
    allowProjectManagement: true
    disableLocalAuth: true
    publicNetworkAccess: 'Enabled'
  }
}

resource project 'Microsoft.CognitiveServices/accounts/projects@2025-06-01' = {
  parent: foundry
  name: 'proj-${n}'
  location: location
  identity: { type: 'SystemAssigned' }
  properties: { displayName: 'proj-${n}', description: 'AI-500 lab project' }
}

resource chat 'Microsoft.CognitiveServices/accounts/deployments@2025-06-01' = {
  parent: foundry
  name: chatModel.name
  sku: { name: 'GlobalStandard', capacity: chatModel.capacity }
  properties: { model: { format: 'OpenAI', name: chatModel.name, version: chatModel.version } }
}

resource embed 'Microsoft.CognitiveServices/accounts/deployments@2025-06-01' = {
  parent: foundry
  name: embedModel.name
  sku: { name: 'GlobalStandard', capacity: embedModel.capacity }
  properties: { model: { format: 'OpenAI', name: embedModel.name, version: embedModel.version } }
  dependsOn: [chat] // one deployment at a time avoids 409 conflicts
}

// ---------- AI Search ----------
resource search 'Microsoft.Search/searchServices@2025-05-01' = {
  name: 'srch-${n}-01'
  location: location
  tags: tags
  sku: { name: 'basic' }
  identity: { type: 'SystemAssigned' }
  properties: {
    replicaCount: 1
    partitionCount: 1
    semanticSearch: 'free'
    authOptions: { aadOrApiKey: { aadAuthFailureMode: 'http401WithBearerChallenge' } }
  }
}

// ---------- Load testing ----------
resource lt 'Microsoft.LoadTestService/loadTests@2022-12-01' = {
  name: 'lt-${n}'
  location: location
  tags: tags
  identity: { type: 'SystemAssigned' }
  properties: {}
}

// ---------- Roles: services (managed identities) ----------
resource rSearchOpenAI 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: foundry
  name: guid(foundry.id, search.id, roles.cognitiveServicesOpenAIUser)
  properties: { principalId: search.identity.principalId, principalType: 'ServicePrincipal', roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.cognitiveServicesOpenAIUser) }
}

resource rSearchCogUser 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: foundry
  name: guid(foundry.id, search.id, roles.cognitiveServicesUser)
  properties: { principalId: search.identity.principalId, principalType: 'ServicePrincipal', roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.cognitiveServicesUser) }
}

resource rProjectSearchReader 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: search
  name: guid(search.id, project.id, roles.searchIndexDataReader)
  properties: { principalId: project.identity.principalId, principalType: 'ServicePrincipal', roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.searchIndexDataReader) }
}

resource rLoadTestKv 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: kv
  name: guid(kv.id, lt.id, roles.keyVaultSecretsUser)
  properties: { principalId: lt.identity.principalId, principalType: 'ServicePrincipal', roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.keyVaultSecretsUser) }
}

// ---------- Roles: people ----------
resource rHumanFoundryUser 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: foundry
  name: guid(foundry.id, humanPrincipalId, roles.foundryUser)
  properties: { principalId: humanPrincipalId, principalType: humanPrincipalType, roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.foundryUser) }
}

resource rHumanFoundryPM 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: foundry
  name: guid(foundry.id, humanPrincipalId, roles.foundryProjectManager)
  properties: { principalId: humanPrincipalId, principalType: humanPrincipalType, roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.foundryProjectManager) }
}

var humanSearchRoles = [roles.searchServiceContributor, roles.searchIndexDataContributor, roles.searchIndexDataReader]
resource rHumanSearch 'Microsoft.Authorization/roleAssignments@2022-04-01' = [for r in humanSearchRoles: {
  scope: search
  name: guid(search.id, humanPrincipalId, r)
  properties: { principalId: humanPrincipalId, principalType: humanPrincipalType, roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', r) }
}]

resource rHumanKv 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: kv
  name: guid(kv.id, humanPrincipalId, roles.keyVaultSecretsOfficer)
  properties: { principalId: humanPrincipalId, principalType: humanPrincipalType, roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.keyVaultSecretsOfficer) }
}

resource rHumanBlob 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  scope: st
  name: guid(st.id, humanPrincipalId, roles.storageBlobDataContributor)
  properties: { principalId: humanPrincipalId, principalType: humanPrincipalType, roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', roles.storageBlobDataContributor) }
}

output foundryName string = foundry.name
output projectEndpoint string = 'https://${foundry.properties.customSubDomainName}.services.ai.azure.com/api/projects/${project.name}'
output searchName string = search.name
output keyVaultName string = kv.name
output loadTestName string = lt.name
