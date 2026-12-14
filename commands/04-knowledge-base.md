# 04 — Foundry IQ: knowledge source + knowledge base (agentic retrieval)

A **knowledge source** points at something to search (here: our index from step 03).
A **knowledge base** groups knowledge sources, plans the queries (optionally with an LLM) and returns
grounding data or a ready answer. Each knowledge base also has an **MCP endpoint**, so a Foundry agent
can call it as a tool (step 05).

```text
agent ──MCP──▶ knowledge base docs-kb ──▶ knowledge source doc-chunks-ks ──▶ index doc-chunks-v1
                    │ (low/medium effort: LLM plans sub-queries)
                    └──▶ gpt-5-mini deployment
```

API versions (checked 2026-12-14):

| Version | Use for |
|---|---|
| `2026-10-01` | GA: knowledge sources, knowledge bases, retrieve, model-backed planning, answer synthesis |
| `2026-11-01-preview` | preview features: MCP endpoint in the docs' sample, `retrieveDefaults`, new source kinds |

Sources: [Create a knowledge base](https://learn.microsoft.com/en-us/azure/search/agentic-retrieval-how-to-create-knowledge-base),
[Search index knowledge source](https://learn.microsoft.com/en-us/azure/search/agentic-knowledge-source-how-to-search-index),
[Retrieve](https://learn.microsoft.com/en-us/azure/search/agentic-retrieval-how-to-retrieve).

## 1. Knowledge source (searchIndex)

Template:
```bash
TOKEN=$(az account get-access-token --scope https://search.azure.com/.default --query accessToken -o tsv)
BASE="https://$SEARCH.search.windows.net"

sed -e "s#__KS__#$KS#" -e "s#__INDEX__#$INDEX#" search/knowledge-source.json |
curl -sf -X PUT "$BASE/knowledgesources/$KS?api-version=$SEARCH_API" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" --data-binary @- | jq '{name, kind}'
```
Example:
```http
PUT https://srch-agentlab-dev-01.search.windows.net/knowledgesources/doc-chunks-ks?api-version=2026-10-01
Authorization: Bearer eyJ0eXAi...
Content-Type: application/json

{
  "name": "doc-chunks-ks",
  "kind": "searchIndex",
  "description": "Document chunks with keywords, vectors and a semantic config.",
  "searchIndexParameters": {
    "searchIndexName": "doc-chunks-v1",
    "semanticConfigurationName": "default-semantic-config",
    "sourceDataFields": [ { "name": "chunk_id" }, { "name": "section_title" }, { "name": "source_url" }, { "name": "page_start" } ]
  }
}
```
`sourceDataFields` = fields returned with each reference (good for citations).

## 2a. Knowledge base — minimal (no model, cheapest)

Template:
```bash
sed -e "s#__KB__#$KB#" -e "s#__KS__#$KS#" search/knowledge-base.minimal.json |
curl -sf -X PUT "$BASE/knowledgebases/$KB?api-version=$SEARCH_API" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" --data-binary @- | jq '{name}'
```
Example:
```http
PUT https://srch-agentlab-dev-01.search.windows.net/knowledgebases/docs-kb?api-version=2026-10-01

{
  "name": "docs-kb",
  "knowledgeSources": [ { "name": "doc-chunks-ks" } ],
  "retrievalReasoningEffort": { "kind": "minimal" },
  "outputMode": "extractiveData"
}
```

## 2b. Knowledge base — low effort with a model (query planning + answer)

Template:
```bash
sed -e "s#__KB__#$KB#" -e "s#__KS__#$KS#" \
    -e "s#__OPENAI_URL__#https://$FOUNDRY.openai.azure.com#" \
    -e "s#__CHAT_DEPLOYMENT__#$CHAT_DEPLOYMENT#" -e "s#__CHAT_MODEL__#$CHAT_MODEL#" search/knowledge-base.low.json |
curl -sf -X PUT "$BASE/knowledgebases/$KB?api-version=$SEARCH_API" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" --data-binary @- | jq '{name, models}'
```
Example:
```http
PUT https://srch-agentlab-dev-01.search.windows.net/knowledgebases/docs-kb?api-version=2026-10-01

{
  "name": "docs-kb",
  "knowledgeSources": [ { "name": "doc-chunks-ks" } ],
  "models": [ { "kind": "azureOpenAI", "azureOpenAIParameters": {
      "resourceUri": "https://aif-agentlab-dev-01.openai.azure.com",
      "deploymentId": "gpt-5-mini", "modelName": "gpt-5-mini" } } ],
  "retrievalReasoningEffort": { "kind": "low" },
  "outputMode": "answerSynthesis"
}
```
- The search identity needs **Cognitive Services OpenAI User** on the Foundry resource (step 03 §2), not on the project.
- `deploymentId` (your name) and `modelName` (the real model) are two different values. `modelName` must be in the supported list
  (gpt-5-mini, gpt-5-nano, gpt-5.4*, gpt-5.5, … ; gpt-4o / gpt-4.1 are deprecated there).
- ⚠ I copied `"outputMode": "answerSynthesis"` from earlier preview versions; the Dec 2026 page calls it "answer synthesis"
  in prose. If the PUT says the value is wrong, use `extractiveData` and check the doc.

## 3. Retrieve (test it before you give it to an agent)

Template (GA, minimal effort → `intents`):
```bash
curl -sf -X POST "$BASE/knowledgebases/$KB/retrieve?api-version=$SEARCH_API" \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" -d '{
  "intents": [ { "type": "semantic", "search": "How many vacation days after three years?" } ],
  "includeActivity": true,
  "knowledgeSourceParams": [ { "knowledgeSourceName": "'"$KS"'", "kind": "searchIndex",
      "includeReferences": true, "includeReferenceSourceData": true } ] }' |
jq '{refs: (.references|length), first: .references[0].sourceData, activity: [.activity[]?.type]}'
```
Example (low effort → `messages`, the model plans sub-queries):
```http
POST https://srch-agentlab-dev-01.search.windows.net/knowledgebases/docs-kb/retrieve?api-version=2026-10-01

{
  "messages": [ { "role": "user", "content": [ { "type": "text", "text": "How many vacation days after three years?" } ] } ],
  "includeActivity": true
}
```
- Minimal effort **rejects** `messages`; use `intents`.
- `activity` shows the sub-queries, token use and time. Good for the "tracing / token optimization" part of the exam.

## 4. MCP endpoint of the knowledge base

```text
https://srch-agentlab-dev-01.search.windows.net/knowledgebases/docs-kb/mcp?api-version=2026-11-01-preview
```
Tool name exposed over MCP: `knowledge_base_retrieve`. Callers need **Search Index Data Reader** on the search service.
Step 05 wires it into an agent.

## Exam notes

- Effort levels: **minimal** (no LLM, one query, cheapest) → **low** → **medium** (more sub-queries, better recall, more tokens, slower).
- Output modes: **extractiveData** (raw chunks, the agent writes the answer) vs **answer synthesis** (KB writes the answer with citations).
  In a multi-agent system you usually want extractive data, so the agent keeps control of the final text.
- Knowledge sources can also be: blob, OneLake, SharePoint (remote / indexed), web (Bing). Index-based ones = you control chunking.
