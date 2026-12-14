using './main.bicep'

param prefix = 'agentlab'
param env = 'dev'
// az ad signed-in-user show --query id -o tsv   (or a group's object ID + humanPrincipalType = 'Group')
param humanPrincipalId = '11111111-2222-3333-4444-555555555555'
param humanPrincipalType = 'User'
