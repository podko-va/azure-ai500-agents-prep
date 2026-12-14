> **Extra (from my earlier RAG templates repo).** Uses the same `config.env`. `$OPENAI` = the Foundry resource name.
> The main exam path is `commands/01`–`07`. Here: classic Azure OpenAI + App Service + Cosmos DB for MongoDB (agent memory / chat history).

# 02 — Cosmos DB for MongoDB (vCore): create, copy data from another Mongo, add a vector index

Source can be MongoDB Atlas, a local Mongo, or another vCore cluster.
Tools: `mongodump`, `mongorestore` (MongoDB Database Tools) and `mongosh`.

## 1. Create the cluster

```bash
az extension add -n cosmosdb-preview      # once

read -rs MONGO_PASSWORD                   # do not type it into the command line

az cosmosdb mongocluster create \
  --cluster-name "$MONGO" -g "$RG" -l "$LOCATION" \
  --administrator-login "$MONGO_ADMIN" \
  --administrator-login-password "$MONGO_PASSWORD" \
  --server-version 7.0 \
  --shard-node-tier M10 --shard-node-disk-size-gb 32 \
  --shard-node-ha false --shard-node-count 1
```

Creating takes 5–15 minutes. M10/M20 are burstable (cheap, good for dev).

## 2. Firewall

Allow other Azure services (the Web App), and your own IP for the copy:

> **Careful:** the `0.0.0.0` rule allows **every** Azure service of **every** customer, not only yours.
> Your password is then the only lock. For prod, use a private endpoint + VNet integration of the
> Web App, or allow only the Web App's outbound IPs:
> `az webapp show -n "$APP" -g "$RG" --query outboundIpAddresses -o tsv`.

```bash
az cosmosdb mongocluster firewall rule create -c "$MONGO" -g "$RG" \
  --rule-name AllowAllAzureServices --start-ip-address 0.0.0.0 --end-ip-address 0.0.0.0

MY_IP=$(curl -s https://api.ipify.org)
az cosmosdb mongocluster firewall rule create -c "$MONGO" -g "$RG" \
  --rule-name "me-$(date +%Y%m%d)" --start-ip-address "$MY_IP" --end-ip-address "$MY_IP"
```

Remove your IP rule when you are done (see [07-verify-and-delete.md](../07-verify-and-delete.md)).

## 3. Connection string

```bash
HOST=$(az cosmosdb mongocluster show -c "$MONGO" -g "$RG" \
  --query "properties.connectionString" -o tsv | sed -E 's#.*@([^/?]+).*#\1#')
echo "$HOST"     # <name>.global.mongocluster.cosmos.azure.com

# URL-encode the password (special chars break the URI)
ENC=$(jq -rn --arg p "$MONGO_PASSWORD" '$p|@uri')
export DEST_URI="mongodb+srv://$MONGO_ADMIN:$ENC@$HOST/?tls=true&authMechanism=SCRAM-SHA-256&retrywrites=false&maxIdleTimeMS=120000"

# Save it for the app
printf %s "$DEST_URI" | az keyvault secret set --vault-name "$KV" -n mongodb-uri --file /dev/stdin -o none
```

Note `retrywrites=false` — vCore does not support retryable writes.

## 4. Copy data from the source Mongo

```bash
read -rs SRC_URI     # mongodb+srv://user:pass@source-host/

# Keep URIs (with passwords) out of argv: put them in 0600 config files
umask 077
printf 'uri: "%s"\n' "$SRC_URI"  > src.yaml
printf 'uri: "%s"\n' "$DEST_URI" > dest.yaml

# Dump one database, skip collections you do not want (sessions, logs, big temp data)
mongodump --config=src.yaml --db=source_db --gzip --archive=dump.archive.gz \
  --excludeCollection=sessions \
  --excludeCollection=verification_tokens \
  --excludeCollectionsWithPrefix=tmp-

# Restore under a NEW db name (rename on the fly)
mongorestore --config=dest.yaml --gzip --archive=dump.archive.gz \
  --nsFrom='source_db.*' --nsTo="$MONGO_DB.*" --nsInclude='source_db.*'

rm dump.archive.gz src.yaml dest.yaml; unset SRC_URI
```

Good to know:
- Personal data (users, chats, logins) — decide **before** the copy if it should move at all.
- If you copy `users` but not the linked `accounts` (or the other way), login can break
  (`OAuthAccountNotLinked` in NextAuth). Copy both or none.
- Add `--drop` to `mongorestore` to overwrite collections that already exist.

## 5. Vector index (in the same database)

Script: [`../../mongo/create-vector-index.js`](../../mongo/create-vector-index.js)

```bash
mongosh "$DEST_URI" --quiet --file mongo/create-vector-index.js
```

What it does (short version):

```js
db.runCommand({
  createIndexes: "chunks",
  indexes: [{
    name: "vector_index",
    key: { embedding: "cosmosSearch" },
    cosmosSearchOptions: { kind: "vector-ivf", numLists: 1, similarity: "COS", dimensions: 1536 }
  }]
});
```

- `dimensions` must match the embedding model (`text-embedding-3-small` = 1536).
- `vector-ivf` works on every tier. `vector-hnsw` and `vector-diskann` give better recall but
  need a bigger tier — check the docs for your tier before switching.
- For IVF, `numLists` ≈ `rows / 1000` (up to 1M rows), `sqrt(rows)` above that. Build the index
  **after** the data is loaded, IVF learns the clusters from existing rows.

Test query: [`../../mongo/vector-query.js`](../../mongo/vector-query.js) — see [verify-rag-baseline.md](verify-rag-baseline.md).
