# Cheat sheet — all commands on one page

Example values only (no variables). Full explanations: [`commands/`](commands/).
Names: `rg-agentlab-dev`, `eastus2`, Foundry `aif-agentlab-dev-01`, project `proj-agentlab-dev`,
search `srch-agentlab-dev-01`, index `doc-chunks-v1`, KS `doc-chunks-ks`, KB `docs-kb`, agent `policy-helper`.

## Region

```bash
az cognitiveservices model list -l eastus2 --query "[?model.name=='gpt-5-mini'].{v:model.version, skus:join(',', model.skus[].name)}" -o table
az cognitiveservices usage list -l eastus2 -o table
az provider show -n Microsoft.Search --query "resourceTypes[?resourceType=='searchServices'].locations" -o tsv
```

## Entra ID + identities

```bash
az ad signed-in-user show --query id -o tsv                     # my object ID
az ad group create --display-name grp-agentlab-devs --mail-nickname grp-agentlab-devs
az ad group member add --group grp-agentlab-devs --member-id <userObjectId>
az identity create -n id-agentlab-dev -g rg-agentlab-dev -l eastus2       # user-assigned MI
az webapp identity assign -n app-agentlab-dev-01 -g rg-agentlab-dev        # system-assigned MI
az ad app create --display-name app-agentlab-cicd --query appId -o tsv     # app registration
az ad sp create --id <appId>                                               # its service principal
az ad app federated-credential create --id <appId> --parameters @github-oidc.json   # GitHub, no secret
```

## Resources

```bash
az login && az account set -s 00000000-0000-0000-0000-000000000000
az group create -n rg-agentlab-dev -l eastus2
az storage account create -n stagentlabdev01 -g rg-agentlab-dev -l eastus2 --sku Standard_LRS --kind StorageV2 --allow-blob-public-access false
az keyvault create -n kv-agentlab-dev-01 -g rg-agentlab-dev -l eastus2 --enable-rbac-authorization true
az monitor log-analytics workspace create -g rg-agentlab-dev -n log-agentlab-dev -l eastus2
az monitor app-insights component create --app appi-agentlab-dev -g rg-agentlab-dev -l eastus2 --workspace log-agentlab-dev
```

## Foundry + models

```bash
az cognitiveservices account create -n aif-agentlab-dev-01 -g rg-agentlab-dev -l eastus2 \
  --kind AIServices --sku S0 --custom-domain aif-agentlab-dev-01 --assign-identity --allow-project-management true
az cognitiveservices account project create -n aif-agentlab-dev-01 -g rg-agentlab-dev --project-name proj-agentlab-dev -l eastus2
az cognitiveservices account list-models -n aif-agentlab-dev-01 -g rg-agentlab-dev -o table
az cognitiveservices account deployment create -n aif-agentlab-dev-01 -g rg-agentlab-dev --deployment-name gpt-5-mini \
  --model-name gpt-5-mini --model-version 2025-08-07 --model-format OpenAI --sku-name GlobalStandard --sku-capacity 50
az cognitiveservices account deployment create -n aif-agentlab-dev-01 -g rg-agentlab-dev --deployment-name text-embedding-3-small \
  --model-name text-embedding-3-small --model-version 1 --model-format OpenAI --sku-name GlobalStandard --sku-capacity 100
az cognitiveservices usage list -l eastus2 -o table      # quota
```
Project endpoint: `https://aif-agentlab-dev-01.services.ai.azure.com/api/projects/proj-agentlab-dev`

## AI Search + index

```bash
az search service create -n srch-agentlab-dev-01 -g rg-agentlab-dev -l eastus2 --sku basic \
  --semantic-search free --identity-type SystemAssigned --auth-options aadOrApiKey --aad-auth-failure-mode http401WithBearerChallenge
TOKEN=$(az account get-access-token --scope https://search.azure.com/.default --query accessToken -o tsv)
curl -X PUT "https://srch-agentlab-dev-01.search.windows.net/indexes/doc-chunks-v1?api-version=2026-10-01" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" --data-binary @search/index.filled.json
curl -X POST "https://srch-agentlab-dev-01.search.windows.net/indexes/doc-chunks-v1/docs/search?api-version=2026-10-01" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"search":"vacation days","vectorQueries":[{"kind":"text","text":"vacation days","fields":"content_vector","k":20}],"queryType":"semantic","semanticConfiguration":"default-semantic-config","top":5}'
```

Tuning (details: commands/03 §6): BM25 `k1` 1.2 / `b` 0.75 (change with `?allowIndexDowntime=true`),
scoring profile `title-boost-fresh`; HNSW `m` 4 · `efConstruction` 400 · `efSearch` 500 (only efSearch changes later);
int8 scalar quantization + rescoring oversampling 4; recall test = same query with `"exhaustive": true`.

## Knowledge source + knowledge base (Foundry IQ)

```bash
curl -X PUT "https://srch-agentlab-dev-01.search.windows.net/knowledgesources/doc-chunks-ks?api-version=2026-10-01" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"name":"doc-chunks-ks","kind":"searchIndex","searchIndexParameters":{"searchIndexName":"doc-chunks-v1","semanticConfigurationName":"default-semantic-config"}}'
curl -X PUT "https://srch-agentlab-dev-01.search.windows.net/knowledgebases/docs-kb?api-version=2026-10-01" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"name":"docs-kb","knowledgeSources":[{"name":"doc-chunks-ks"}],"retrievalReasoningEffort":{"kind":"minimal"},"outputMode":"extractiveData"}'
curl -X POST "https://srch-agentlab-dev-01.search.windows.net/knowledgebases/docs-kb/retrieve?api-version=2026-10-01" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"intents":[{"type":"semantic","search":"vacation days after 3 years"}],"includeActivity":true}'
```
MCP: `https://srch-agentlab-dev-01.search.windows.net/knowledgebases/docs-kb/mcp?api-version=2026-11-01-preview` (tool `knowledge_base_retrieve`)

## Agent

```bash
AI=$(az account get-access-token --scope https://ai.azure.com/.default --query accessToken -o tsv)
P=https://aif-agentlab-dev-01.services.ai.azure.com/api/projects/proj-agentlab-dev
curl -X POST "$P/agents?api-version=v1" -H "Authorization: Bearer $AI" -H "Content-Type: application/json" \
  -d '{"name":"policy-helper","definition":{"kind":"prompt","model":"gpt-5-mini","instructions":"Answer from company policies."}}'
curl -X POST "$P/agents/policy-helper/endpoint/protocols/openai/responses?api-version=v1" -H "Authorization: Bearer $AI" \
  -H "Content-Type: application/json" -d '{"input":[{"role":"user","content":"How many vacation days?"}]}'
curl "$P/agents?api-version=v1" -H "Authorization: Bearer $AI"
curl -X DELETE "$P/agents/policy-helper?api-version=v1" -H "Authorization: Bearer $AI"
```

## Roles (managed identities, no keys)

| Who | Role | On |
|---|---|---|
| search MI | Cognitive Services OpenAI User (vectorizer, KB model) | Foundry resource |
| search MI | Cognitive Services User (KB for agents) | Foundry resource |
| project MI | Search Index Data Reader | search service |
| you | Search Service Contributor + Search Index Data Contributor | search service |
| you | Foundry User / Foundry Project Manager | Foundry resource |
| web app MI | Key Vault Secrets User | Key Vault |

```bash
az role assignment create --assignee-object-id <objectId> --assignee-principal-type <User|Group|ServicePrincipal> --role "<role>" --scope <resourceId>
az role assignment list --assignee <objectId> --all -o table
az role assignment list --scope <resourceId> --include-inherited -o table
az role assignment delete --assignee <objectId> --role "<role>" --scope <resourceId>
az role definition list --name "<role>" --query "[].{name:roleName, id:name}" -o table
```
Full table (14 assignments) and examples: [commands/00-entra-id-and-roles.md](commands/00-entra-id-and-roles.md).

## Load testing

```bash
az load create -n lt-agentlab-dev -g rg-agentlab-dev -l eastus2
az load test create --load-test-resource lt-agentlab-dev -g rg-agentlab-dev --test-id smoke-health \
  --test-plan loadtest/requests.json --test-type URL --engine-instances 1
az load test create --load-test-resource lt-agentlab-dev -g rg-agentlab-dev --test-id locust-app-search \
  --test-plan loadtest/locustfile.py --test-type Locust --engine-instances 1 \
  --env LOCUST_HOST=https://app-agentlab-dev-01.azurewebsites.net LOCUST_USERS=10 LOCUST_SPAWN_RATE=2 LOCUST_RUN_TIME=300
az load test-run create --load-test-resource lt-agentlab-dev -g rg-agentlab-dev --test-id smoke-health --test-run-id run-001
az load test-run show --load-test-resource lt-agentlab-dev -g rg-agentlab-dev --test-run-id run-001 -o table
az load test-run download-files --load-test-resource lt-agentlab-dev -g rg-agentlab-dev --test-run-id run-001 --path ./loadtest-results --report
```

## Infrastructure as code (commands/08)

```bash
terraform -chdir=infra/terraform init && terraform -chdir=infra/terraform apply      # resources + roles
az deployment group create -g rg-agentlab-dev -f infra/bicep/main.bicep -p infra/bicep/main.bicepparam   # same with Bicep
bash scripts/apply-data-plane.sh          # index, KS, KB, connection, agent from JSON templates
bash scripts/export-data-plane.sh         # live settings → state/dev/*.json (drift check, private)
az group export -n rg-agentlab-dev --skip-all-params > arm-export.json    # ARM snapshot of what exists
aztfexport resource-group rg-agentlab-dev                                  # existing → Terraform
terraform -chdir=infra/terraform destroy
```

## Clean up

```bash
az group delete -n rg-agentlab-dev --yes --no-wait
az cognitiveservices account purge -n aif-agentlab-dev-01 -g rg-agentlab-dev -l eastus2
```

## API versions (2026-12-14)

| Service | Version |
|---|---|
| AI Search indexes, KS, KB | `2026-10-01` GA · `2026-11-01-preview` |
| Foundry agents | `v1` (classic `/assistants` retires 2027-03-31) |
| Azure OpenAI data plane | `2024-10-21` |
| Project connections (ARM) | `2025-10-01-preview` |
| Load test YAML | `version: v0.1` |

## Tokens

| Audience | Scope |
|---|---|
| Foundry agents | `https://ai.azure.com/.default` |
| AI Search | `https://search.azure.com/.default` |
| Azure OpenAI | `https://cognitiveservices.azure.com/.default` |
| ARM (`az rest`) | default |
