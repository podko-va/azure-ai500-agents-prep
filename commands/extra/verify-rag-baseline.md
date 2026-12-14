> **Extra (from my earlier RAG templates repo).** Uses the same `config.env`. `$OPENAI` = the Foundry resource name.
> The main exam path is `commands/01`–`07`. Here: classic Azure OpenAI + App Service + Cosmos DB for MongoDB (agent memory / chat history).

# 03 — Check that everything works

## 1. What is in the resource group

```bash
az resource list -g "$RG" --query "[].{name:name, type:type}" -o table
az lock list -g "$RG" -o table
az role assignment list -g "$RG" --include-inherited \
  --query "[].{who:principalName, role:roleDefinitionName, scope:scope}" -o table
```

## 2. Azure OpenAI: embeddings work

```bash
OAI_KEY=$(az cognitiveservices account keys list -n "$OPENAI" -g "$RG" --query key1 -o tsv)

curl -sf "https://$OPENAI.openai.azure.com/openai/deployments/$EMBED_DEPLOYMENT/embeddings?api-version=$OPENAI_API" \
  -H "api-key: $OAI_KEY" -H "Content-Type: application/json" \
  -d '{"input":"how do I renew my benefits?"}' | jq '.data[0].embedding' > vec.json

jq length vec.json     # 1536
```

## 3. AI Search

```bash
ADMIN_KEY=$(az search admin-key show -g "$RG" --service-name "$SEARCH" --query primaryKey -o tsv)
BASE="https://$SEARCH.search.windows.net"
H=(-H "api-key: $ADMIN_KEY" -H "Content-Type: application/json")

# Index exists and how many docs
curl -sf "${H[@]}" "$BASE/indexes/$INDEX/docs/\$count?api-version=$SEARCH_API"; echo

# IMPORTANT: the vector profile has a vectorizer.
# Without it, text queries silently run as keyword-only. Azure gives no error.
curl -sf "${H[@]}" "$BASE/indexes/$INDEX?api-version=$SEARCH_API" | jq '.vectorSearch.profiles'

# Hybrid query: keywords + vector (made by the vectorizer from the text) + semantic reranker
curl -sf "${H[@]}" "$BASE/indexes/$INDEX/docs/search?api-version=$SEARCH_API" -d '{
  "search": "renew benefits",
  "vectorQueries": [{ "kind": "text", "text": "renew benefits", "fields": "content_vector", "k": 20 }],
  "queryType": "semantic", "semanticConfiguration": "default-semantic-config",
  "select": "chunk_id,title,section_title", "top": 5
}' | jq '.value[] | {score: .["@search.score"], rerank: .["@search.rerankerScore"], title, section_title}'
```

If the vector query returns `401/403`: the search identity has no **Cognitive Services OpenAI User**
role on the OpenAI account (see 01, step 5). Role changes can take 5–10 minutes.

Check the query key is read only (write must fail with 403):

```bash
curl -s -o /dev/null -w "%{http_code}\n" -X POST "$BASE/indexes/$INDEX/docs/index?api-version=$SEARCH_API" \
  -H "api-key: $QUERY_KEY" -H "Content-Type: application/json" -d '{"value":[]}'
```

## 4. Mongo

```bash
mongosh "$DEST_URI" --quiet --eval '
  const d = db.getSiblingDB(process.env.MONGO_DB);
  d.getCollectionNames().sort().forEach(c => print(c.padEnd(30), d[c].estimatedDocumentCount()));
'

# Compare with the source (counts should match for copied collections)
mongosh "$SRC_URI" --quiet --eval 'db.getSiblingDB("source_db").getCollectionNames().forEach(c => print(c, db.getSiblingDB("source_db")[c].estimatedDocumentCount()))'

# Vector index exists + test query with the vector from step 2
mongosh "$DEST_URI" --quiet --eval 'printjson(db.getSiblingDB(process.env.MONGO_DB).chunks.getIndexes().map(i => i.name))'
QUERY_VECTOR_FILE=vec.json mongosh "$DEST_URI" --quiet --file mongo/vector-query.js
```

## 5. Web App

```bash
az webapp show -n "$APP" -g "$RG" --query "{state:state, host:defaultHostName}" -o table
curl -s -o /dev/null -w "%{http_code}\n" "https://$APP.azurewebsites.net/api/health"

# Key Vault references: every setting should say "Resolved"
az rest --method get --url \
  "https://management.azure.com$(az webapp show -n "$APP" -g "$RG" --query id -o tsv)/config/configreferences/appsettings?api-version=2022-03-01" \
  --query "value[].{name:name, status:properties.status}" -o table

# Live logs
az webapp log config -n "$APP" -g "$RG" --docker-container-logging filesystem
az webapp log tail -n "$APP" -g "$RG"
```

If a Key Vault reference shows `AccessToKeyVaultDenied` after you added the role:
a restart is often **not** enough, Azure caches the status. Change any app setting
(add a dummy one, then remove it) — this forces a re-check.

## 6. Cost

```bash
az consumption usage list --start-date "$(date -d '-30 days' +%F)" --end-date "$(date +%F)" \
  --query "[?contains(instanceId, '$RG')].{res:instanceName, cost:pretaxCost}" -o table
```

AI Search is usually the biggest line (Standard ≈ $250/month, Basic ≈ $75/month).
