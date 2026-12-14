#!/usr/bin/env bash
# Back up one Azure environment into a local folder before you change or delete it.
# READ-ONLY for Azure: it only reads and downloads. It never changes or deletes anything.
#
# Usage:
#   az login
#   source config.env                      # SUB, RG, SEARCH, KV, ... (see config.example.env)
#   bash scripts/backup.sh [out_dir]
#
# Optional (off by default):
#   BACKUP_SECRETS=1    also save Key Vault secret VALUES and app settings (they contain secrets!)
#   BACKUP_BLOBS=1      download all blob containers of $STORAGE
#   MONGO_URI=...       mongodump of the database (export it; user data = personal data, store carefully)
#   TF_DIR=path         terraform state pull from that folder (state has secrets inside)
#
# Result:
#   <out>/data/       configs, no secrets  -> OK for a shared team folder
#   <out>/secrets/    secrets (chmod 700)  -> private folder only, 1-2 people
#   <out>/mongo/      database dump        -> where it goes = team decision
#   <out>/REPORT.txt  OK / FAIL per step
set -u
umask 077   # every file this script writes is readable only by you

: "${SUB:?source config.env first}" "${RG:?}"
SEARCH=${SEARCH:-}; KV=${KV:-}; STORAGE=${STORAGE:-}
SEARCH_API=${SEARCH_API:-2024-07-01}
OUT=${1:-$HOME/azure-backup-$RG-$(date +%Y-%m-%d)}

for t in az jq curl; do command -v $t >/dev/null || { echo "need $t"; exit 1; }; done

# Secrets never go on a command line (other users can read it with `ps`).
# curl reads the api-key header from stdin; mongodump reads the URI from a 0600 temp file.
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
scurl() { printf 'header = "api-key: %s"\n' "$KEY" | curl -sf -K - "$@"; }

D="$OUT/data"; S="$OUT/secrets"
mkdir -p "$D"/{search,apps,openai,mongo} "$S"
chmod 700 "$S"
REPORT="$OUT/REPORT.txt"; : > "$REPORT"
ok()   { echo "OK   $*" | tee -a "$REPORT"; }
fail() { echo "FAIL $*" | tee -a "$REPORT"; }
run()  { local label=$1; shift; if "$@"; then ok "$label"; else fail "$label"; fi; }

az account set -s "$SUB" || { echo "az login first"; exit 1; }
echo "Subscription: $(az account show --query name -o tsv)   RG: $RG   OUT: $OUT"

echo "== 1. Inventory (what existed)"
run "resource list"    bash -c "az resource list -g '$RG' -o json > '$D/resources.json'"
run "ARM export"       bash -c "az group export -n '$RG' --skip-all-params -o json > '$D/arm-export.json' 2> '$D/arm-export.warnings.txt'"
run "locks"            bash -c "az lock list -g '$RG' -o json > '$D/locks.json'"
run "role assignments" bash -c "az role assignment list -g '$RG' --include-inherited -o json > '$D/role-assignments.json'"
run "public IPs"       bash -c "az network public-ip list -g '$RG' --query '[].{name:name,ip:ipAddress,sku:sku.name}' -o json > '$D/public-ips.json'"

echo "== 2. Web apps"
for APP in $(az webapp list -g "$RG" --query "[].name" -o tsv); do
  run "$APP config"    bash -c "az webapp config show -g '$RG' -n '$APP' -o json > '$D/apps/$APP-config.json'"
  run "$APP hostnames" bash -c "az webapp config hostname list -g '$RG' --webapp-name '$APP' -o json > '$D/apps/$APP-hostnames.json'"
  # setting NAMES are safe; VALUES only with BACKUP_SECRETS=1
  run "$APP setting names" bash -c "az webapp config appsettings list -g '$RG' -n '$APP' --query '[].name' -o json > '$D/apps/$APP-setting-names.json'"
  if [ "${BACKUP_SECRETS:-0}" = 1 ]; then
    run "$APP settings"  bash -c "az webapp config appsettings list -g '$RG' -n '$APP' -o json > '$S/$APP-appsettings.json'"
    run "$APP connstr"   bash -c "az webapp config connection-string list -g '$RG' -n '$APP' -o json > '$S/$APP-connstrings.json'"
  fi
done

echo "== 3. Model deployments (names, versions, capacity)"
for ACC in $(az cognitiveservices account list -g "$RG" --query "[].name" -o tsv); do
  run "$ACC deployments" bash -c "az cognitiveservices account deployment list -g '$RG' -n '$ACC' -o json > '$D/openai/$ACC-deployments.json'"
done

echo "== 4. AI Search (definitions + documents)"
if [ -n "$SEARCH" ]; then
  KEY=$(az search admin-key show -g "$RG" --service-name "$SEARCH" --query primaryKey -o tsv 2>/dev/null)
  if [ -z "$KEY" ]; then fail "search admin key ($SEARCH)"; else
    BASE="https://$SEARCH.search.windows.net"
    for T in indexes synonymmaps indexers datasources skillsets; do
      run "search $T" scurl -o "$D/search/$T.json" "$BASE/$T?api-version=$SEARCH_API"
    done
    # Documents. Fields with retrievable=false (usually the vectors) are NOT returned:
    # you must re-compute embeddings when you restore.
    for IDX in $(jq -r '.value[].name' "$D/search/indexes.json" 2>/dev/null); do
      F="$D/search/docs-$IDX.jsonl"; : > "$F"; SKIP=0
      while :; do
        R=$(scurl -H 'Content-Type: application/json' \
          -d "{\"search\":\"*\",\"top\":1000,\"skip\":$SKIP}" \
          "$BASE/indexes/$IDX/docs/search?api-version=$SEARCH_API") || { fail "docs $IDX (skip=$SKIP)"; break; }
        N=$(echo "$R" | jq '.value | length'); echo "$R" | jq -c '.value[]' >> "$F"
        SKIP=$((SKIP+N)); [ "$N" -lt 1000 ] && break
        [ "$SKIP" -ge 100000 ] && { fail "docs $IDX: >100k docs, skip limit reached"; break; }
      done
      ok "docs $IDX: $(wc -l < "$F") docs"
    done
    # Vectorizers are easy to lose (often added by hand in the portal) -> show them in the report
    echo "     vectorizers: $(jq -c '[.value[] | {index: .name, vectorizers: [.vectorSearch.vectorizers[]?.name]}]' "$D/search/indexes.json" 2>/dev/null)" | tee -a "$REPORT"
  fi
  unset KEY
else
  echo "     SEARCH not set, skipped"
fi

echo "== 5. Key Vault"
if [ -n "$KV" ]; then
  run "kv secret names" bash -c "az keyvault secret list --vault-name '$KV' --query '[].name' -o json > '$D/keyvault-secret-names.json'"
  if [ "${BACKUP_SECRETS:-0}" = 1 ]; then
    mkdir -p "$S/keyvault"
    for N in $(jq -r '.[]' "$D/keyvault-secret-names.json" 2>/dev/null); do
      run "kv secret $N" bash -c "az keyvault secret show --vault-name '$KV' -n '$N' --query value -o tsv > '$S/keyvault/$N.txt'"
    done
    for N in $(az keyvault certificate list --vault-name "$KV" --query '[].name' -o tsv 2>/dev/null); do
      run "kv cert $N" az keyvault certificate download --vault-name "$KV" -n "$N" -f "$S/keyvault/cert-$N.pem" -e PEM
    done
  fi
fi

echo "== 6. Blobs (optional)"
if [ "${BACKUP_BLOBS:-0}" = 1 ] && [ -n "$STORAGE" ]; then
  for C in $(az storage container list --account-name "$STORAGE" --auth-mode login --query "[].name" -o tsv); do
    mkdir -p "$D/blobs/$C"
    run "blobs $C" az storage blob download-batch --account-name "$STORAGE" --auth-mode login \
      -s "$C" -d "$D/blobs/$C" --overwrite -o none
  done
fi

echo "== 7. Mongo (optional)"
if [ -n "${MONGO_URI:-}" ]; then
  export MONGO_URI
  mkdir -p "$OUT/mongo"; chmod 700 "$OUT/mongo"
  printf 'uri: "%s"\n' "$MONGO_URI" > "$TMP/mongo.yaml"
  run "mongodump" mongodump --config="$TMP/mongo.yaml" --gzip --archive="$OUT/mongo/mongo.archive.gz"
  # index definitions (incl. cosmosSearch vector indexes) as JSON, to re-create them later.
  # mongosh gets the URI from the environment, not from argv.
  command -v mongosh >/dev/null && run "mongo index definitions" bash -c "MONGO_URI=\"\$MONGO_URI\" mongosh --nodb --quiet --eval '
    db = connect(process.env.MONGO_URI);
    const out = {};
    db.adminCommand({listDatabases: 1}).databases.map(x => x.name)
      .filter(n => ![\"admin\", \"local\", \"config\"].includes(n))
      .forEach(n => { const d = db.getSiblingDB(n);
        d.getCollectionNames().forEach(c => { out[n + \".\" + c] = d[c].getIndexes(); }); });
    print(JSON.stringify(out, null, 2));' > '$D/mongo/indexes.json'"
fi

echo "== 8. Terraform state (optional)"
if [ -n "${TF_DIR:-}" ]; then
  mkdir -p "$S/terraform"
  ( cd "$TF_DIR" && terraform state pull > "$S/terraform/terraform.tfstate" ) && ok "tfstate" || fail "tfstate"
fi

echo
echo "Done: $OUT"
echo "FAIL count: $(grep -c '^FAIL' "$REPORT")   (details: $REPORT)"
du -sh "$OUT"/* 2>/dev/null
