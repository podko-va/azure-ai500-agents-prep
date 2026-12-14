# 07 — Check everything, then delete

## Check (one line each)

```bash
source config.env
az resource list -g "$RG" --query "[].{type:type, name:name}" -o table

# Foundry
az cognitiveservices account show -n "$FOUNDRY" -g "$RG" --query "{state:properties.provisioningState, projects:properties.allowProjectManagement}"
az cognitiveservices account project list -n "$FOUNDRY" -g "$RG" --query "[].name" -o tsv
az cognitiveservices account deployment list -n "$FOUNDRY" -g "$RG" --query "[].name" -o tsv

# Search
TOKEN=$(az account get-access-token --scope https://search.azure.com/.default --query accessToken -o tsv)
BASE="https://$SEARCH.search.windows.net"
curl -s "$BASE/indexes/$INDEX/docs/\$count?api-version=$SEARCH_API" -H "Authorization: Bearer $TOKEN"; echo
curl -s "$BASE/indexes/$INDEX?api-version=$SEARCH_API" -H "Authorization: Bearer $TOKEN" | jq '[.vectorSearch.profiles[].vectorizer]'   # must not be [null]
curl -s "$BASE/knowledgesources?api-version=$SEARCH_API" -H "Authorization: Bearer $TOKEN" | jq '[.value[].name]'
curl -s "$BASE/knowledgebases?api-version=$SEARCH_API"   -H "Authorization: Bearer $TOKEN" | jq '[.value[].name]'

# Agent
AZURE_AI_AUTH_TOKEN=$(az account get-access-token --scope https://ai.azure.com/.default --query accessToken -o tsv)
curl -s "$PROJECT_ENDPOINT/agents?api-version=v1" -H "Authorization: Bearer $AZURE_AI_AUTH_TOKEN" | jq '[.data[].name]'

# Load testing
az load test list --load-test-resource "$LOADTEST" -g "$RG" --query "[].testId" -o tsv
```

Example of a good result:
```text
doc count: 1
vectorizers: ["content-vectorizer"]
knowledge sources: ["doc-chunks-ks"]
knowledge bases: ["docs-kb"]
agents: ["policy-helper"]
```

## Delete

**Back up first:** `bash scripts/backup.sh` (read-only for Azure, see the script header).

Whole lab at once:
```bash
az group delete -n rg-agentlab-dev --yes --no-wait
```

The Foundry resource stays **soft-deleted** and keeps its name (and quota) for 48 h. Purge it:
```bash
az cognitiveservices account list-deleted -o table
az cognitiveservices account purge -n aif-agentlab-dev-01 -g rg-agentlab-dev -l eastus2
```

Key Vault also stays soft-deleted (free, a safety net). Purge only if you need the name now:
```bash
az keyvault purge -n kv-agentlab-dev-01 -l eastus2
```

One by one (cheapest things to keep, most expensive to delete first):
```bash
az search service delete -n srch-agentlab-dev-01 -g rg-agentlab-dev --yes     # Basic tier bills every hour, even idle
az load delete -n lt-agentlab-dev -g rg-agentlab-dev --yes
az webapp delete -n app-agentlab-dev-01 -g rg-agentlab-dev
az cognitiveservices account deployment delete -n aif-agentlab-dev-01 -g rg-agentlab-dev --deployment-name gpt-5-mini
```

## What costs money while idle

| Resource | Idle cost |
|---|---|
| AI Search Basic | yes, fixed per hour → delete after a lab day |
| App Service B1 | yes, fixed per hour |
| Foundry resource + Standard/GlobalStandard deployments | no (pay per token) |
| Load Testing | pay per VUH of runs; check the pricing page for any fixed monthly part (not confirmed here) |
| Storage, Key Vault, Log Analytics | cents |
