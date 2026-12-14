// Run a vector search against the cosmosSearch index.
//   QUERY_VECTOR_FILE=vec.json mongosh "$DEST_URI" --quiet --file mongo/vector-query.js
// vec.json = a JSON array of numbers (see notes/03-verify.md for how to get it from Azure OpenAI).

const fs = require("fs");
const dbName = process.env.MONGO_DB || "docqa";
const coll = process.env.COLLECTION || "chunks";
const k = Number(process.env.K || 5);
const vector = JSON.parse(fs.readFileSync(process.env.QUERY_VECTOR_FILE || "vec.json", "utf8"));

const d = db.getSiblingDB(dbName);
const results = d[coll].aggregate([
  { $search: { cosmosSearch: { vector, path: "embedding", k } } },
  { $project: { _id: 0, doc_id: 1, title: 1, score: { $meta: "searchScore" } } },
]).toArray();

if (results.length === 0) {
  print("No results. Check: index exists, `embedding` field name, vector length = index dimensions.");
}
results.forEach((r, i) => print(`${i + 1}. ${r.score.toFixed(4)}  ${r.doc_id}  ${r.title || ""}`));
