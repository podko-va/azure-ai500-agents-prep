// mongosh "$DEST_URI" --quiet --file mongo/create-vector-index.js
// Env (optional): MONGO_DB, COLLECTION, DIMENSIONS, KIND (vector-ivf | vector-hnsw | vector-diskann)

const dbName = process.env.MONGO_DB || "docqa";
const coll = process.env.COLLECTION || "chunks";
const dims = Number(process.env.DIMENSIONS || 1536);
const kind = process.env.KIND || "vector-ivf";

const d = db.getSiblingDB(dbName);
const rows = d[coll].estimatedDocumentCount();

const options = { kind, similarity: "COS", dimensions: dims };
if (kind === "vector-ivf") {
  options.numLists = Math.max(1, rows <= 1e6 ? Math.round(rows / 1000) : Math.round(Math.sqrt(rows)));
} else if (kind === "vector-hnsw") {
  options.m = 16;
  options.efConstruction = 64;
} else if (kind === "vector-diskann") {
  options.maxDegree = 32;
  options.lBuild = 50;
}

print(`db=${dbName} collection=${coll} rows=${rows} options=${JSON.stringify(options)}`);

const res = d.runCommand({
  createIndexes: coll,
  indexes: [{ name: "vector_index", key: { embedding: "cosmosSearch" }, cosmosSearchOptions: options }],
});
printjson(res);

// Normal indexes that the app filters on
d[coll].createIndex({ doc_id: 1 });

print("Indexes now:");
d[coll].getIndexes().forEach((i) => print(` - ${i.name}: ${JSON.stringify(i.key)}`));
