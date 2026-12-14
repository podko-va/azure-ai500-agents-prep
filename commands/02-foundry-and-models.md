# 02 — Foundry resource, project and model deployments

A **Foundry resource** is an Azure AI Services account (`--kind AIServices`). It holds the model
deployments. A **project** lives inside it and holds agents, connections, evaluations and traces.

```text
Foundry resource  aif-agentlab-dev-01   (kind AIServices, custom domain, managed identity)
 ├─ deployment  gpt-5-mini               (chat / agent model)
 ├─ deployment  text-embedding-3-small   (embeddings for the index + vectorizer)
 └─ project     proj-agentlab-dev
      ├─ agents        policy-helper
      ├─ connections   kb-mcp-connection  → AI Search knowledge base (MCP)
      └─ tracing       → Application Insights
```

Needs Azure CLI **2.80+** (`az version`, `az upgrade`).
Source: [Create a Foundry project](https://learn.microsoft.com/en-us/azure/foundry/how-to/create-projects) (Azure CLI tab).

## 1. Foundry resource

Template:
```bash
az cognitiveservices account create -n "$FOUNDRY" -g "$RG" -l "$LOCATION" \
  --kind AIServices --sku S0 \
  --custom-domain "$FOUNDRY" \
  --assign-identity \
  --allow-project-management true
```
Example:
```bash
az cognitiveservices account create -n aif-agentlab-dev-01 -g rg-agentlab-dev -l eastus2 \
  --kind AIServices --sku S0 \
  --custom-domain aif-agentlab-dev-01 \
  --assign-identity \
  --allow-project-management true
```

- `--allow-project-management` can **not** be changed later. Without it you get an old-style account with no projects.
- `--custom-domain` must be globally unique (error `CustomDomainInUse` otherwise).

Check:
```bash
az cognitiveservices account show -n aif-agentlab-dev-01 -g rg-agentlab-dev --query properties.provisioningState -o tsv
```

## 2. Project

Template:
```bash
az cognitiveservices account project create -n "$FOUNDRY" -g "$RG" \
  --project-name "$PROJECT" -l "$LOCATION"
```
Example:
```bash
az cognitiveservices account project create -n aif-agentlab-dev-01 -g rg-agentlab-dev \
  --project-name proj-agentlab-dev -l eastus2
```

Project endpoint (used by SDKs and REST):
```text
https://aif-agentlab-dev-01.services.ai.azure.com/api/projects/proj-agentlab-dev
```

List / delete:
```bash
az cognitiveservices account project list -n aif-agentlab-dev-01 -g rg-agentlab-dev -o table
az cognitiveservices account project delete -n aif-agentlab-dev-01 -g rg-agentlab-dev --project-name proj-agentlab-dev
```

## 3. Roles for people

| Role | Who | Can do |
|---|---|---|
| Foundry User | developers | use deployments, create agents |
| Foundry Project Manager | lead | + create project connections (needed for the KB MCP tool) |
| Foundry Account Owner / Foundry Owner | admins | manage the resource |

Template:
```bash
az role assignment create --role "Foundry User" \
  --assignee "$(az ad signed-in-user show --query id -o tsv)" --assignee-principal-type User \
  --scope "$(az cognitiveservices account show -n "$FOUNDRY" -g "$RG" --query id -o tsv)"
```
Example (role by GUID also works: Foundry User = `53ca6127-db72-4b80-b1b0-d745d6d5456d`):
```bash
az role assignment create --role 53ca6127-db72-4b80-b1b0-d745d6d5456d \
  --assignee dev@contoso.com --assignee-principal-type User \
  --scope /subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-agentlab-dev/providers/Microsoft.CognitiveServices/accounts/aif-agentlab-dev-01
```

## 4. Find a model and version

```bash
az cognitiveservices account list-models -n aif-agentlab-dev-01 -g rg-agentlab-dev \
  --query "[?contains(name,'gpt-5') || contains(name,'embedding')].{name:name, version:version, format:format}" -o table

# quota left in the region
az cognitiveservices usage list -l eastus2 -o table
```

## 5. Deploy the chat model

Template:
```bash
az cognitiveservices account deployment create -n "$FOUNDRY" -g "$RG" \
  --deployment-name "$CHAT_DEPLOYMENT" \
  --model-name "$CHAT_MODEL" --model-version "$CHAT_MODEL_VERSION" --model-format OpenAI \
  --sku-name GlobalStandard --sku-capacity 50
```
Example:
```bash
az cognitiveservices account deployment create -n aif-agentlab-dev-01 -g rg-agentlab-dev \
  --deployment-name gpt-5-mini \
  --model-name gpt-5-mini --model-version 2025-08-07 --model-format OpenAI \
  --sku-name GlobalStandard --sku-capacity 50
```

## 6. Deploy the embedding model

Template:
```bash
az cognitiveservices account deployment create -n "$FOUNDRY" -g "$RG" \
  --deployment-name "$EMBED_DEPLOYMENT" \
  --model-name "$EMBED_MODEL" --model-version "$EMBED_MODEL_VERSION" --model-format OpenAI \
  --sku-name GlobalStandard --sku-capacity 100
```
Example:
```bash
az cognitiveservices account deployment create -n aif-agentlab-dev-01 -g rg-agentlab-dev \
  --deployment-name text-embedding-3-small \
  --model-name text-embedding-3-small --model-version 1 --model-format OpenAI \
  --sku-name GlobalStandard --sku-capacity 100
```

Check:
```bash
az cognitiveservices account deployment list -n aif-agentlab-dev-01 -g rg-agentlab-dev \
  --query "[].{name:name, model:properties.model.name, ver:properties.model.version, sku:sku.name, cap:sku.capacity}" -o table
```

## Exam notes

- `--sku-capacity` is in **thousands of tokens per minute** (50 = 50K TPM).
- **Standard** = data stays in the region. **GlobalStandard** = routed worldwide, more quota, cheaper. **DataZone** = inside a geography (US / EU).
  Data residency questions → Standard or DataZone. Throughput/cost questions → GlobalStandard or Provisioned (PTU).
- gpt-4o and gpt-4.1 families are marked deprecated in the Foundry IQ model table (Dec 2026). Use gpt-5.x for new work.
- "Match task demands to model family capacities" is a skill on the exam: small model (mini/nano) for routing and
  classification, bigger reasoning model for planning, embedding model only for vectors.
