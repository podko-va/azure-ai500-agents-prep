> **Extra (from my earlier RAG templates repo).** Uses the same `config.env`. `$OPENAI` = the Foundry resource name.
> The main exam path is `commands/01`–`07`. Here: classic Azure OpenAI + App Service + Cosmos DB for MongoDB (agent memory / chat history).

# Extra — RAG baseline: OpenAI, Search, App Service (classic way)

Order matters: some steps need the ID or key of a resource made earlier.
Run everything in one terminal after `source config.env`.

```text
Resource group
 ├─ Storage account + container   (source PDFs / docs)
 ├─ Key Vault (RBAC mode)          (secrets for the app)
 ├─ Azure OpenAI + 2 deployments   (embeddings + chat)
 ├─ AI Search + index              (vector + keyword + semantic)
 ├─ Cosmos DB for MongoDB (vCore)  (app data + vector index) → see 02
 └─ App Service plan + Web App     (Node app, managed identity)
```

## 0. Login and pick the subscription

```bash
az login
az account set -s "$SUB"
az account show --query "{name:name, id:id}" -o table   # check it is the right one!

# One-time: preview extension for Mongo vCore commands
az extension add -n cosmosdb-preview
```

## 1. Resource group

```bash
az group create -n "$RG" -l "$LOCATION" --tags project="$PREFIX" env="$ENV"
```

## 2. Storage account + container

```bash
az storage account create -n "$STORAGE" -g "$RG" -l "$LOCATION" \
  --sku Standard_LRS --kind StorageV2 \
  --min-tls-version TLS1_2 --allow-blob-public-access false

az storage container create -n "$CONTAINER" --account-name "$STORAGE" --auth-mode login

# Upload a local folder of docs
az storage blob upload-batch --account-name "$STORAGE" --auth-mode login \
  -d "$CONTAINER" -s ./docs --overwrite
```

`--auth-mode login` needs the role **Storage Blob Data Contributor** on the account.
If you only have Contributor, use the key instead:

```bash
SK=$(az storage account keys list -g "$RG" -n "$STORAGE" --query "[0].value" -o tsv)
az storage container create -n "$CONTAINER" --account-name "$STORAGE" --account-key "$SK"
```

Copy blobs between two accounts (server side, nothing goes through your laptop):

```bash
az storage blob copy start-batch \
  --account-name "$STORAGE" --account-key "$SK" --destination-container "$CONTAINER" \
  --source-account-name "<src-account>" --source-account-key "<src-key>" --source-container "<src-container>"
```

## 3. Key Vault (RBAC mode)

```bash
az keyvault create -n "$KV" -g "$RG" -l "$LOCATION" --enable-rbac-authorization true

# Give yourself rights to write secrets
az role assignment create --assignee "$(az ad signed-in-user show --query id -o tsv)" \
  --role "Key Vault Secrets Officer" --scope "$(az keyvault show -n "$KV" --query id -o tsv)"

# Put a secret from stdin: not in shell history, not on the command line (`ps` shows argv)
read -rs VALUE && printf %s "$VALUE" | az keyvault secret set --vault-name "$KV" -n mongo-password --file /dev/stdin -o none; unset VALUE
```

> **Secrets on the command line.** Anything you pass as an argument (`--value`, `-H "api-key: ..."`,
> `--uri=...`) can be read by other users on the same machine with `ps` while the command runs.
> On a shared machine or CI runner, feed secrets through stdin, a `0600` file or an environment variable.
> For curl: `printf 'header = "api-key: %s"\n' "$ADMIN_KEY" | curl -K - ...` (used in `scripts/backup.sh`).

## 4. Azure OpenAI + model deployments

> **Skip this step if you did `commands/02`.** The Foundry resource already serves the models, and `$OPENAI` points to it.
> Run it only for a stand-alone Azure OpenAI account (then set `OPENAI` to a different name in `config.env`).

```bash
az cognitiveservices account create -n "$OPENAI" -g "$RG" -l "$LOCATION" \
  --kind OpenAI --sku S0 --custom-domain "$OPENAI" --yes

az cognitiveservices account deployment create -n "$OPENAI" -g "$RG" \
  --deployment-name "$EMBED_DEPLOYMENT" \
  --model-name text-embedding-3-small --model-version "1" --model-format OpenAI \
  --sku-name GlobalStandard --sku-capacity 100

az cognitiveservices account deployment create -n "$OPENAI" -g "$RG" \
  --deployment-name "$CHAT_DEPLOYMENT" \
  --model-name gpt-4o-mini --model-version "2024-07-18" --model-format OpenAI \
  --sku-name GlobalStandard --sku-capacity 100

az cognitiveservices account deployment list -n "$OPENAI" -g "$RG" \
  --query "[].{name:name, model:properties.model.name, ver:properties.model.version, cap:sku.capacity}" -o table
```

Check quota first if a deployment fails:
`az cognitiveservices usage list -l "$LOCATION" -o table`.

## 5. AI Search service

> Skip if you did `commands/03` (same service).

```bash
az search service create -n "$SEARCH" -g "$RG" -l "$LOCATION" \
  --sku basic --replica-count 1 --partition-count 1 \
  --semantic-search free --identity-type SystemAssigned
```

Note: SKU can not be changed in place. Basic → Standard means a new service + copy indexes.

Let the search service call OpenAI with its own identity (needed for the vectorizer, no API key):

```bash
az role assignment create \
  --assignee-object-id "$(az search service show -n "$SEARCH" -g "$RG" --query identity.principalId -o tsv)" \
  --assignee-principal-type ServicePrincipal \
  --role "Cognitive Services OpenAI User" \
  --scope "$(az cognitiveservices account show -n "$OPENAI" -g "$RG" --query id -o tsv)"
```

## 6. Search index (vector + keyword + semantic)

The schema is in [`../../search/index.json`](../../search/index.json). It has a **vectorizer**, so the
service can turn a text query into a vector by itself.

```bash
ADMIN_KEY=$(az search admin-key show -g "$RG" --service-name "$SEARCH" --query primaryKey -o tsv)
BASE="https://$SEARCH.search.windows.net"

# fill the OpenAI URL into the template and PUT it (PUT = create or update, safe to re-run)
sed -e "s#__OPENAI_URL__#https://$OPENAI.openai.azure.com#" \
    -e "s#__EMBED_DEPLOYMENT__#$EMBED_DEPLOYMENT#" \
    -e "s#__INDEX__#$INDEX#" search/index.json |
curl -sf -X PUT "$BASE/indexes/$INDEX?api-version=$SEARCH_API" \
  -H "api-key: $ADMIN_KEY" -H "Content-Type: application/json" --data-binary @- | jq '{name, fields: (.fields|length)}'

# Query key for the app (read only). Never give the admin key to an app.
QUERY_KEY=$(az search query-key create -g "$RG" --service-name "$SEARCH" -n app-readonly --query key -o tsv)
```

## 7. Cosmos DB for MongoDB (vCore) + data copy + vector index

See [cosmos-mongo-memory-and-vector-index.md](cosmos-mongo-memory-and-vector-index.md).

## 8. App Service plan + Web App

```bash
az appservice plan create -n "$PLAN" -g "$RG" -l "$LOCATION" --sku B1 --is-linux

az webapp create -n "$APP" -g "$RG" -p "$PLAN" --runtime "NODE:22-lts" \
  --assign-identity "[system]"

az webapp config set -n "$APP" -g "$RG" --always-on true --health-check-path /api/health
```

Let the app read secrets from Key Vault:

```bash
az role assignment create \
  --assignee-object-id "$(az webapp identity show -n "$APP" -g "$RG" --query principalId -o tsv)" \
  --assignee-principal-type ServicePrincipal \
  --role "Key Vault Secrets User" \
  --scope "$(az keyvault show -n "$KV" --query id -o tsv)"
```

App settings. Secrets go as **Key Vault references**, not as plain text:

```bash
az webapp config appsettings set -n "$APP" -g "$RG" -o none --settings \
  AZURE_SEARCH_ENDPOINT="https://$SEARCH.search.windows.net" \
  AZURE_SEARCH_INDEX="$INDEX" \
  AZURE_OPENAI_ENDPOINT="https://$OPENAI.openai.azure.com" \
  AZURE_OPENAI_EMBED_DEPLOYMENT="$EMBED_DEPLOYMENT" \
  AZURE_OPENAI_CHAT_DEPLOYMENT="$CHAT_DEPLOYMENT" \
  "MONGODB_URI=@Microsoft.KeyVault(SecretUri=https://$KV.vault.azure.net/secrets/mongodb-uri/)" \
  "AZURE_SEARCH_API_KEY=@Microsoft.KeyVault(SecretUri=https://$KV.vault.azure.net/secrets/search-query-key/)"

# Or load many settings from a JSON file ([{ "name": ..., "value": ..., "slotSetting": false }])
az webapp config appsettings set -n "$APP" -g "$RG" --settings @app-settings.json -o none
```

Deploy a zip:

```bash
az webapp deploy -n "$APP" -g "$RG" --src-path app.zip --type zip
```

## 9. (Optional) Protect important resources from deletion

```bash
az lock create -n do-not-delete -g "$RG" --lock-type CanNotDelete \
  --resource-type Microsoft.Network/publicIPAddresses --resource "<ip-name>"
```
