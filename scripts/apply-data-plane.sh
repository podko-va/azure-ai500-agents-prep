#!/usr/bin/env bash
# Re-create the data-plane setup after `terraform apply` / Bicep deploy, from the templates in this repo.
# Safe to re-run: index / KS / KB use PUT (create or update). The agent gets a new version if it exists.
#
#   source config.env && bash scripts/apply-data-plane.sh            # KB_MODE=minimal (default) or low
set -euo pipefail
: "${SEARCH:?source config.env first}" "${FOUNDRY:?}" "${PROJECT:?}" "${PROJECT_ENDPOINT:?}"
KB_MODE=${KB_MODE:-minimal}
BASE="https://$SEARCH.search.windows.net"
OPENAI_URL="https://$FOUNDRY.openai.azure.com"
KB_MCP_URL="$BASE/knowledgebases/$KB/mcp?api-version=$SEARCH_PREVIEW_API"
STOKEN=$(az account get-access-token --scope https://search.azure.com/.default --query accessToken -o tsv)

fill() { sed -e "s#__INDEX__#$INDEX#g" -e "s#__KS__#$KS#g" -e "s#__KB__#$KB#g" \
             -e "s#__OPENAI_URL__#$OPENAI_URL#g" -e "s#__EMBED_DEPLOYMENT__#$EMBED_DEPLOYMENT#g" \
             -e "s#__CHAT_DEPLOYMENT__#$CHAT_DEPLOYMENT#g" -e "s#__CHAT_MODEL__#$CHAT_MODEL#g" \
             -e "s#__AGENT_NAME__#$AGENT_NAME#g" -e "s#__KB_CONNECTION__#$KB_CONNECTION#g" -e "s#__KB_MCP_URL__#$KB_MCP_URL#g" "$1"; }
put() { fill "$2" | curl -sf -X PUT "$BASE/$1?api-version=$SEARCH_API" -H "Authorization: Bearer $STOKEN" \
          -H "Content-Type: application/json" --data-binary @- >/dev/null && echo "OK   $1"; }

put "indexes/$INDEX"          search/index.json
put "knowledgesources/$KS"    search/knowledge-source.json
put "knowledgebases/$KB"      "search/knowledge-base.$KB_MODE.json"

PROJECT_ID=$(az cognitiveservices account project show -n "$FOUNDRY" -g "$RG" --project-name "$PROJECT" --query id -o tsv)
TMP=$(mktemp); trap 'rm -f "$TMP"' EXIT
fill agent/kb-connection.json > "$TMP"
az rest --method put --url "https://management.azure.com$PROJECT_ID/connections/$KB_CONNECTION?api-version=2025-10-01-preview" \
  --body @"$TMP" -o none && echo "OK   connection $KB_CONNECTION"

ATOKEN=$(az account get-access-token --scope https://ai.azure.com/.default --query accessToken -o tsv)
if curl -sf "$PROJECT_ENDPOINT/agents/$AGENT_NAME?api-version=$AGENTS_API" -H "Authorization: Bearer $ATOKEN" >/dev/null; then
  fill agent/agent.json | jq '{definition, description}' |
    curl -sf -X POST "$PROJECT_ENDPOINT/agents/$AGENT_NAME/versions?api-version=$AGENTS_API" \
      -H "Authorization: Bearer $ATOKEN" -H "Content-Type: application/json" --data-binary @- >/dev/null && echo "OK   agent $AGENT_NAME (new version)"
else
  fill agent/agent.json |
    curl -sf -X POST "$PROJECT_ENDPOINT/agents?api-version=$AGENTS_API" \
      -H "Authorization: Bearer $ATOKEN" -H "Content-Type: application/json" --data-binary @- >/dev/null && echo "OK   agent $AGENT_NAME (created)"
fi
echo "Next: upload docs to blob and (re)load the index — commands/03 §4 or an indexer."
