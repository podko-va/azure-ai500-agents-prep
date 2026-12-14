#!/usr/bin/env bash
# Save the data-plane settings that ARM / Terraform / Bicep do NOT hold:
#   AI Search indexes, knowledge sources, knowledge bases, synonym maps, + Foundry agent definitions.
# Read-only for Azure. Writes JSON (no secrets) to state/$ENV/ so you can commit it and diff it.
#
#   source config.env && bash scripts/export-data-plane.sh
#   git diff state/        # what changed in the portal since the last export?
set -euo pipefail
: "${SEARCH:?source config.env first}" "${ENV:?}" "${PROJECT_ENDPOINT:?}"
for t in az jq curl; do command -v $t >/dev/null || { echo "need $t"; exit 1; }; done

OUT="state/$ENV"; mkdir -p "$OUT"/{indexes,knowledgesources,knowledgebases,synonymmaps,agents}
BASE="https://$SEARCH.search.windows.net"
STOKEN=$(az account get-access-token --scope https://search.azure.com/.default --query accessToken -o tsv)
ATOKEN=$(az account get-access-token --scope https://ai.azure.com/.default --query accessToken -o tsv)

# drop server-only fields and anything that looks like a secret
clean='del(.["@odata.etag"], .["@odata.context"]) | walk(if type=="object" then del(.apiKey, .["@odata.etag"]) else . end)'

for kind in indexes knowledgesources knowledgebases synonymmaps; do
  names=$(curl -sf "$BASE/$kind?api-version=$SEARCH_API&\$select=name" -H "Authorization: Bearer $STOKEN" | jq -r '.value[].name') || { echo "SKIP $kind"; continue; }
  for n in $names; do
    curl -sf "$BASE/$kind/$n?api-version=$SEARCH_API" -H "Authorization: Bearer $STOKEN" | jq -S "$clean" > "$OUT/$kind/$n.json"
    echo "OK   $kind/$n"
  done
done

for a in $(curl -sf "$PROJECT_ENDPOINT/agents?api-version=$AGENTS_API" -H "Authorization: Bearer $ATOKEN" | jq -r '.data[].name'); do
  curl -sf "$PROJECT_ENDPOINT/agents/$a?api-version=$AGENTS_API" -H "Authorization: Bearer $ATOKEN" | jq -S "$clean" > "$OUT/agents/$a.json"
  echo "OK   agents/$a"
done

az group export -n "$RG" --skip-all-params -o json > "$OUT/arm-export.json" 2>/dev/null && echo "OK   arm-export.json (ARM snapshot, for reference)" || echo "WARN az group export failed (some resource types can't be exported)"
echo "Saved to $OUT/. Vectors and documents are NOT here: keep the source files in blob storage and re-index."
