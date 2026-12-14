# My own practice questions

There is no official practice assessment yet, so I write my own. 5 per week, scenario style, like the real exam.
Answer under a `<details>` block so I can test myself later.

## Example

**Q1.** A team has one agent that searches HR docs and another that files tickets in ServiceNow. Filing a ticket
must be checked by a person. Which setting does this with the least code?

<details><summary>Answer</summary>

Put the ticket tool behind MCP with `require_approval: "always"` (human in the loop on the tool call).
The search tool can stay `never`. Why not a separate approval agent: more cost and latency, same result.
</details>

**Q2.** A knowledge base answers questions about product codes badly ("XR-200" finds "XR-300"). Vector search is on,
semantic ranker is on. What is the most likely cause and fix?

<details><summary>Answer</summary>

Vector-only recall: embeddings blur exact codes. Make sure the query is **hybrid** (keywords + vector) so BM25 matches
the exact code, and put codes in a searchable `keywords` field.
</details>

**Q3.** Text queries to an index return results, but quality dropped after the index was re-created from a script.
No errors. What do you check first?

<details><summary>Answer</summary>

The vector profile lost its **vectorizer**. A knowledge base (or app) that sends only text then gets
keyword-only retrieval without any error. (An explicit `"kind": "text"` vector query would fail loudly instead.)
`GET /indexes/{name}` → `vectorSearch.profiles[].vectorizer` must not be null.
</details>

## Week 1
## Week 2
## Week 3
## Week 4
## Week 5
