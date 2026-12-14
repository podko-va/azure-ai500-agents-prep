# 03 — Azure AI Search: service + index (searchable fields + vectors + vectorizer + semantic)

The index schema is in [`../search/index.json`](../search/index.json).

| Field | Type | Flags | Why |
|---|---|---|---|
| `chunk_id` | String | **key**, filterable | one row = one chunk |
| `doc_id` | String | filterable, facetable | group chunks of one file, delete a file |
| `title`, `section_title`, `content` | String | **searchable** (`en.microsoft`) | BM25 keyword search + semantic ranker |
| `category`, `keywords` | String / Collection | searchable, filterable, facetable | filters like `category eq 'hr'` |
| `source_url`, `page_start` | String / Int32 | retrievable, sortable | citations |
| `updated_at` | DateTimeOffset | filterable, sortable | freshness filters |
| `content_vector` | Collection(Edm.Single), 1536 dims | searchable, `retrievable: false` | vector search (HNSW, cosine) |

Plus:
- **vectorizer** `content-vectorizer` (Azure OpenAI, `text-embedding-3-small`) → the service turns a text query into a vector by itself.
- **semantic configuration** `default-semantic-config` (set as default) → semantic reranker and Foundry IQ knowledge bases use it.
- **BM25 tuning** (`k1`, `b`, scoring profile with field weights + freshness) and **vector tuning** (HNSW `m` / `efConstruction` / `efSearch`, exact kNN profile, int8 compression with rescoring) → §6.

API version for indexes: **`2026-10-01`** (GA, checked 2026-12-14).

## 1. Search service

Template:
```bash
az search service create -n "$SEARCH" -g "$RG" -l "$LOCATION" \
  --sku basic --replica-count 1 --partition-count 1 \
  --semantic-search free \
  --identity-type SystemAssigned \
  --auth-options aadOrApiKey --aad-auth-failure-mode http401WithBearerChallenge
```
Example:
```bash
az search service create -n srch-agentlab-dev-01 -g rg-agentlab-dev -l eastus2 \
  --sku basic --replica-count 1 --partition-count 1 \
  --semantic-search free \
  --identity-type SystemAssigned \
  --auth-options aadOrApiKey --aad-auth-failure-mode http401WithBearerChallenge
```

- `--auth-options aadOrApiKey` turns on Entra ID (RBAC) next to keys. Agents and Foundry IQ use RBAC.
- SKU can not be changed in place. Basic → Standard means a new service and a re-index.
- Free tier: one per subscription, no managed identity → not good for this lab.

## 2. Roles

Search → Foundry (the vectorizer and knowledge base call the models with the search identity):

Template:
```bash
az role assignment create \
  --assignee-object-id "$(az search service show -n "$SEARCH" -g "$RG" --query identity.principalId -o tsv)" \
  --assignee-principal-type ServicePrincipal \
  --role "Cognitive Services OpenAI User" \
  --scope "$(az cognitiveservices account show -n "$FOUNDRY" -g "$RG" --query id -o tsv)"
```
Example:
```bash
az role assignment create \
  --assignee-object-id 22222222-3333-4444-5555-666666666666 \
  --assignee-principal-type ServicePrincipal \
  --role "Cognitive Services OpenAI User" \
  --scope /subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-agentlab-dev/providers/Microsoft.CognitiveServices/accounts/aif-agentlab-dev-01
```

You (to create and load the index with a token instead of a key):
```bash
SCOPE=$(az search service show -n srch-agentlab-dev-01 -g rg-agentlab-dev --query id -o tsv)
ME=$(az ad signed-in-user show --query id -o tsv)
az role assignment create --assignee "$ME" --role "Search Service Contributor"     --scope "$SCOPE"
az role assignment create --assignee "$ME" --role "Search Index Data Contributor"  --scope "$SCOPE"
az role assignment create --assignee "$ME" --role "Search Index Data Reader"       --scope "$SCOPE"
```

## 3. Create the index (PUT = create or update, safe to re-run)

Template:
```bash
TOKEN=$(az account get-access-token --scope https://search.azure.com/.default --query accessToken -o tsv)
BASE="https://$SEARCH.search.windows.net"

sed -e "s#__OPENAI_URL__#https://$FOUNDRY.openai.azure.com#" \
    -e "s#__EMBED_DEPLOYMENT__#$EMBED_DEPLOYMENT#" \
    -e "s#__INDEX__#$INDEX#" search/index.json |
curl -sf -X PUT "$BASE/indexes/$INDEX?api-version=$SEARCH_API" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" --data-binary @- |
jq '{name, fields: (.fields|length), vectorizers: [.vectorSearch.vectorizers[].name]}'
```
Example (the same request, as it goes over the wire):
```bash
curl -X PUT "https://srch-agentlab-dev-01.search.windows.net/indexes/doc-chunks-v1?api-version=2026-10-01" \
  -H "Authorization: Bearer eyJ0eXAi..." -H "Content-Type: application/json" \
  --data-binary @search/index.filled.json
# where index.filled.json has:
#   "name": "doc-chunks-v1"
#   "resourceUri": "https://aif-agentlab-dev-01.openai.azure.com"
#   "deploymentId": "text-embedding-3-small"
```

**Check the vectorizer is really there** (no vectorizer = text queries silently fall back to keyword only):
```bash
curl -s "https://srch-agentlab-dev-01.search.windows.net/indexes/doc-chunks-v1?api-version=2026-10-01" \
  -H "Authorization: Bearer $TOKEN" | jq '.vectorSearch.profiles, .vectorSearch.vectorizers'
```

## 4. Load one document (embed it, then push it)

Template:
```bash
OAI_TOKEN=$(az account get-access-token --scope https://cognitiveservices.azure.com/.default --query accessToken -o tsv)
TEXT="Employees get 20 vacation days after three years of service."

VEC=$(curl -sf "https://$FOUNDRY.openai.azure.com/openai/deployments/$EMBED_DEPLOYMENT/embeddings?api-version=$OPENAI_API" \
  -H "Authorization: Bearer $OAI_TOKEN" -H "Content-Type: application/json" \
  -d "$(jq -n --arg t "$TEXT" '{input:$t}')" | jq -c '.data[0].embedding')

jq -n --arg t "$TEXT" --argjson v "$VEC" '{value:[{
  "@search.action":"mergeOrUpload", chunk_id:"hr-handbook-p12-1", doc_id:"hr-handbook",
  title:"HR handbook", section_title:"Vacation", content:$t, category:"hr",
  keywords:["vacation","leave"], source_url:"https://example.com/hr.pdf#page=12",
  page_start:12, updated_at:"2026-12-01T00:00:00Z", content_vector:$v }]}' |
curl -sf -X POST "$BASE/indexes/$INDEX/docs/index?api-version=$SEARCH_API" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" --data-binary @- | jq '.value[].status'
```
Example (request body shape, vector cut short):
```http
POST https://srch-agentlab-dev-01.search.windows.net/indexes/doc-chunks-v1/docs/index?api-version=2026-10-01
{ "value": [ { "@search.action": "mergeOrUpload", "chunk_id": "hr-handbook-p12-1", "doc_id": "hr-handbook",
  "title": "HR handbook", "section_title": "Vacation", "content": "Employees get 20 vacation days ...",
  "category": "hr", "keywords": ["vacation","leave"], "source_url": "https://example.com/hr.pdf#page=12",
  "page_start": 12, "updated_at": "2026-12-01T00:00:00Z", "content_vector": [0.0123, -0.0456, ...1536 numbers] } ] }
```

For many files use an **indexer + skillset** (Split + AzureOpenAIEmbedding skill = "integrated vectorization"),
or the portal wizard *Import data (new)*. The wizard writes the same kind of index.

## 5. Query: hybrid (keywords + vector via vectorizer) + semantic reranker

Template:
```bash
curl -sf -X POST "$BASE/indexes/$INDEX/docs/search?api-version=$SEARCH_API" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" -d '{
  "search": "how many vacation days after 3 years",
  "vectorQueries": [ { "kind": "text", "text": "how many vacation days after 3 years", "fields": "content_vector", "k": 20 } ],
  "queryType": "semantic", "semanticConfiguration": "default-semantic-config",
  "filter": "category eq '\''hr'\''",
  "select": "chunk_id,section_title,source_url,page_start", "top": 5 }' |
jq '.value[] | {chunk_id, score: ."@search.score", rerank: ."@search.rerankerScore"}'
```
Example: same call with `https://srch-agentlab-dev-01.search.windows.net/indexes/doc-chunks-v1/docs/search?api-version=2026-10-01`.

`"kind": "text"` works **only** if the field's profile has a vectorizer. Otherwise you must send `"kind": "vector"` with numbers.

## 6. Tuning: BM25 (keyword side) and the vector index

Both are in [`../search/index.json`](../search/index.json).

### BM25 — `similarity` + scoring profile

```json
"similarity": { "@odata.type": "#Microsoft.Azure.Search.BM25Similarity", "k1": 1.2, "b": 0.75 },
"scoringProfiles": [ { "name": "title-boost-fresh",
  "text": { "weights": { "section_title": 3, "title": 2, "keywords": 2, "content": 1 } },
  "functions": [ { "type": "freshness", "fieldName": "updated_at", "boost": 2, "interpolation": "quadratic",
                   "freshness": { "boostingDuration": "P365D" } } ],
  "functionAggregation": "sum" } ]
```

| Setting | Default | Turn it up when | Turn it down when |
|---|---|---|---|
| `k1` (0–3) | 1.2 | a word repeated many times should count more (long technical text) | repeats are noise (boilerplate, headers on every page) |
| `b` (0–1) | 0.75 | long chunks win too often → punish length more | chunks are all about the same size → `b` near 0 |
| field weights | all 1 | a hit in a title / keywords should beat a hit in body text | — |
| freshness function | none | newer documents should win (policies, prices) | history questions |

- Change `k1` / `b` on an existing index: PUT with `?allowIndexDowntime=true` (index is offline for a few seconds).
  The similarity **type** can't change after the index is created.
- Use the profile per query: `"scoringProfile": "title-boost-fresh"` (or set `"defaultScoringProfile"` in the index).
- Analyzer matters as much as BM25: `en.microsoft` does stemming (vacation / vacations). Analyzer can't change on an
  existing field → new field or new index.
- Check scores: add `"debug": "all"` (preview API) or compare `@search.score` with and without the profile.

### Vector index — HNSW, exact kNN, compression

```json
"algorithms": [
  { "name": "default-hnsw", "kind": "hnsw", "hnswParameters": { "metric": "cosine", "m": 4, "efConstruction": 400, "efSearch": 500 } },
  { "name": "exact-knn", "kind": "exhaustiveKnn", "exhaustiveKnnParameters": { "metric": "cosine" } } ],
"compressions": [ { "name": "sq-int8", "kind": "scalarQuantization",
  "scalarQuantizationParameters": { "quantizedDataType": "int8" },
  "rescoringOptions": { "enableRescoring": true, "defaultOversampling": 4, "rescoreStorageMethod": "preserveOriginals" } } ],
"profiles": [
  { "name": "default-vector-profile", "algorithm": "default-hnsw", "vectorizer": "content-vectorizer", "compression": "sq-int8" },
  { "name": "exact-vector-profile", "algorithm": "exact-knn", "vectorizer": "content-vectorizer" } ]
```

| Setting | Range / default | Higher = | Change later? |
|---|---|---|---|
| `metric` | cosine (use what the embedding model was trained for; OpenAI → cosine) | — | no (rebuild) |
| `m` | 4–10, default 4 | better recall, more memory, slower indexing | no (rebuild) |
| `efConstruction` | 100–1000, default 400 | better graph, slower indexing | no (rebuild) |
| `efSearch` | 100–1000, default 500 | better recall, slower queries | yes |
| `exhaustiveKnn` | — | exact results, slow on big indexes | — use it to **measure** HNSW recall, or for small / filtered sets |
| scalar quantization `int8` | — | ~4× smaller vectors, tiny quality loss | add to a **new** field |
| binary quantization | — | ~28× smaller, needs rescoring | add to a **new** field |
| `defaultOversampling` | e.g. 4 | fetch k×4 compressed candidates, rescore with full vectors → quality back | yes |
| `stored: false` | — | saves storage, but no rescoring with originals and no way to read vectors | no |
| `dimensions` | 1536 for text-embedding-3-small | must equal the model output | no |

Why compression matters: vector size limits per partition are tight on Basic/S1. int8 + rescoring is the usual
"cheaper with almost the same quality" answer.

### Query-time knobs

```json
{
  "search": "vacation days after three years",
  "scoringProfile": "title-boost-fresh",
  "vectorQueries": [ {
    "kind": "text", "text": "vacation days after three years", "fields": "content_vector",
    "k": 50, "weight": 1.0, "exhaustive": false, "oversampling": 4 } ],
  "vectorFilterMode": "preFilter",
  "filter": "category eq 'hr'",
  "queryType": "semantic", "semanticConfiguration": "default-semantic-config",
  "top": 5
}
```
- `k` = vector candidates fed into RRF; `top` = results returned. `k` 50 → semantic ranker gets a full 50 to rerank.
- `weight` = how much the vector side counts in RRF against BM25 (e.g. 0.5 = keywords matter more).
- `exhaustive: true` = exact kNN for this one query, even on an HNSW field. Good for recall tests.
- `vectorFilterMode: preFilter` = filter first, then search (never loses matches; default). `postFilter` = faster but can
  return fewer than `k` (see the post-filtering trap in exam/04).

### Measure, don't guess

```bash
# same question: HNSW vs exact. If the top 10 IDs differ a lot, raise efSearch (or m + rebuild).
for EX in false true; do
  curl -s -X POST "$BASE/indexes/$INDEX/docs/search?api-version=$SEARCH_API" \
    -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" -d '{
    "vectorQueries":[{"kind":"text","text":"vacation days","fields":"content_vector","k":10,"exhaustive":'$EX'}],
    "select":"chunk_id","top":10}' | jq -c "[.value[].chunk_id]"
done
```
Recall@10 of HNSW vs exact = how many IDs match ÷ 10. Do the same for BM25 settings with a small list of
questions where you know the right chunk.

## 7. Query key for apps (read only)

```bash
az search query-key create -g rg-agentlab-dev --service-name srch-agentlab-dev-01 -n app-readonly --query key -o tsv
```
Never give an app the admin key. Better: give the app's managed identity **Search Index Data Reader** and use no key at all.

## Exam notes

- Hybrid = BM25 + vector, merged with **RRF**. Semantic ranker reorders the top 50 after that.
- `retrievable: false` on vectors saves bandwidth; `stored: false` saves storage but then you can never get the vector back.
- Chunking, embedding quality and retrieval precision are named in the skills outline ("multi-agent RAG architecture").
- "Vector-only recall" is one of the four context-window failure modes in the outline: pure vector search misses exact
  names, codes and numbers. Hybrid fixes that.
