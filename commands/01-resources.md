# 01 — Base resources (login, resource group, storage, Key Vault, logs)

Each step has two blocks:

- **Template** — uses variables from `config.env` (`source config.env` first).
- **Example** — the same command with real-looking values, no variables. Read this one to see the shape.

Exam link: *Secure, govern, and deploy* (Key Vault, RBAC) and *Evaluate, optimize, and monitor* (App Insights, tracing).

## 0. Login and pick the subscription

Template:
```bash
az login
az account set -s "$SUB"
az account show --query "{name:name, id:id}" -o table
```
Example:
```bash
az login
az account set -s 00000000-0000-0000-0000-000000000000
az account show --query "{name:name, id:id}" -o table
```

Check that the resource providers are registered (one time per subscription):
```bash
for p in Microsoft.CognitiveServices Microsoft.Search Microsoft.Storage Microsoft.KeyVault \
         Microsoft.OperationalInsights Microsoft.Insights Microsoft.LoadTestService Microsoft.Web; do
  az provider register -n $p --wait
done
```

## 1. Resource group

Template:
```bash
az group create -n "$RG" -l "$LOCATION" --tags project="$PREFIX" env="$ENV"
```
Example:
```bash
az group create -n rg-agentlab-dev -l eastus2 --tags project=agentlab env=dev
```

## 2. Storage account + container (source documents)

Template:
```bash
az storage account create -n "$STORAGE" -g "$RG" -l "$LOCATION" \
  --sku Standard_LRS --kind StorageV2 --min-tls-version TLS1_2 --allow-blob-public-access false

az role assignment create --assignee "$(az ad signed-in-user show --query id -o tsv)" \
  --role "Storage Blob Data Contributor" \
  --scope "$(az storage account show -n "$STORAGE" -g "$RG" --query id -o tsv)"

az storage container create -n "$CONTAINER" --account-name "$STORAGE" --auth-mode login
az storage blob upload-batch --account-name "$STORAGE" --auth-mode login -d "$CONTAINER" -s ./docs --overwrite
```
Example:
```bash
az storage account create -n stagentlabdev01 -g rg-agentlab-dev -l eastus2 \
  --sku Standard_LRS --kind StorageV2 --min-tls-version TLS1_2 --allow-blob-public-access false

az role assignment create --assignee 11111111-2222-3333-4444-555555555555 \
  --role "Storage Blob Data Contributor" \
  --scope /subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-agentlab-dev/providers/Microsoft.Storage/storageAccounts/stagentlabdev01

az storage container create -n source-docs --account-name stagentlabdev01 --auth-mode login
az storage blob upload-batch --account-name stagentlabdev01 --auth-mode login -d source-docs -s ./docs --overwrite
```

## 3. Key Vault (RBAC mode)

Template:
```bash
az keyvault create -n "$KV" -g "$RG" -l "$LOCATION" --enable-rbac-authorization true

az role assignment create --assignee "$(az ad signed-in-user show --query id -o tsv)" \
  --role "Key Vault Secrets Officer" --scope "$(az keyvault show -n "$KV" --query id -o tsv)"

# secret from stdin: not in shell history, not visible in `ps`
read -rs VALUE && printf %s "$VALUE" | az keyvault secret set --vault-name "$KV" -n search-query-key --file /dev/stdin -o none; unset VALUE
```
Example:
```bash
az keyvault create -n kv-agentlab-dev-01 -g rg-agentlab-dev -l eastus2 --enable-rbac-authorization true

az role assignment create --assignee 11111111-2222-3333-4444-555555555555 \
  --role "Key Vault Secrets Officer" \
  --scope /subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-agentlab-dev/providers/Microsoft.KeyVault/vaults/kv-agentlab-dev-01

read -rs VALUE && printf %s "$VALUE" | az keyvault secret set --vault-name kv-agentlab-dev-01 -n search-query-key --file /dev/stdin -o none; unset VALUE
```

## 4. Log Analytics + Application Insights (for Foundry tracing)

Template:
```bash
az monitor log-analytics workspace create -g "$RG" -n "$LOGS" -l "$LOCATION"

az monitor app-insights component create --app "$APPINSIGHTS" -g "$RG" -l "$LOCATION" \
  --workspace "$(az monitor log-analytics workspace show -g "$RG" -n "$LOGS" --query id -o tsv)"
```
Example:
```bash
az monitor log-analytics workspace create -g rg-agentlab-dev -n log-agentlab-dev -l eastus2

az monitor app-insights component create --app appi-agentlab-dev -g rg-agentlab-dev -l eastus2 \
  --workspace /subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-agentlab-dev/providers/Microsoft.OperationalInsights/workspaces/log-agentlab-dev
```

Then connect it to the Foundry project in the portal: **Foundry → project → Tracing → connect Application Insights**.
Every agent run then shows up as a trace (tokens, tool calls, latency).

## Notes

- Role assignments need **Owner** or **User Access Administrator**. Contributor is not enough.
- New role assignments can take a few minutes to work. A 403 right after an assignment is normal; wait and retry.
