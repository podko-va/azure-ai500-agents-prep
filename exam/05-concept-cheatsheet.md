# Concept cheat sheet (the lists the exam loves)

## Orchestration patterns

| Pattern | How it works | Use when | Watch out |
|---|---|---|---|
| **Sequential** | A → B → C, each step uses the last output | fixed pipeline (extract → check → write) | one slow step slows all |
| **Parallel / concurrent** | same input to many agents, then merge | independent checks, voting, speed | merge logic, cost × N |
| **Hub-and-spoke** | a central hub routes to specialists, results come back to the hub | many specialists, central control and audit | hub is a bottleneck |
| **Orchestrator–subagent** | a planner splits the goal, spawns subagents, combines | open tasks, unknown number of steps | limit spawning, depth, tokens |
| **Peer-to-peer** | agents talk directly (often via A2A) | agents owned by different teams/vendors | harder to trace, needs strong auth |

Agent Framework names: sequential, concurrent, handoff, group chat, magentic (manager + dynamic plan).
Foundry **workflows** (portal) give sequential, group chat and human-in-the-loop without code.

## MCP vs A2A

| | MCP | A2A |
|---|---|---|
| Connects | agent → **tool / data** | agent → **another agent** |
| Unit | tools, resources, prompts | agent card, tasks, messages |
| On Azure | Functions, Logic Apps, **API Management** (expose any API as MCP), Foundry IQ KB endpoint | Foundry agents as A2A endpoints, Agent Framework |
| Pick it when | "give the agent a capability" | "reuse an agent another team owns, without its internals" |

## Memory tiers

| Tier | Lives | Example store | Lifecycle |
|---|---|---|---|
| Session (short-term) | one conversation | Foundry conversation, Redis, Cosmos container per thread | TTL, deleted with the chat |
| Shared team state | one task across agents | Cosmos DB / workflow state, checkpoints | until the task ends |
| Long-term semantic | across sessions | vector store (AI Search, Cosmos DB vector), Foundry memory | retention policy, per-tenant partition, user can delete |

Partition key = tenant + user from the **auth token**, never from a client-sent ID.

## Context-window failures

| Name | What happens | Fix |
|---|---|---|
| **Sliding-window amnesia** | old turns are cut, a key fact from turn 2 is lost | pin facts in a summary / memory, not only the window |
| **Summary drift** | summaries of summaries change the meaning | keep source facts, re-summarize from originals, structured state |
| **Vector-only recall** | embeddings miss exact names, codes, numbers | hybrid search (BM25 + vector), keyword fields |
| **Entity continuity** | "he / that contract" points to the wrong thing across turns or agents | entity tracking, explicit IDs in shared state |

Context management verbs from the outline: **accumulate, retrieve, inject, compact**.

## Auth flows

| Flow | Who the call is "as" | Use |
|---|---|---|
| Managed identity | the agent / service itself | agent → Azure resources (best default) |
| **On-behalf-of (OBO)** | the signed-in user, token exchanged down the chain | agent must see only what the user may see |
| User impersonation | the user, delegated scope | user-facing tools (Graph, SharePoint) |
| OAuth 2.0 (client credentials / auth code) | an app or a user at a third party | external SaaS tools via MCP |
| API key | whoever holds the key | last resort; keep in Key Vault, rotate |

## Guardrails — 4 places

1. **User input** — Prompt Shields (jailbreak), content filters, PII detection.
2. **Tool call** — allowed tools only, argument validation, approval for risky actions.
3. **Tool response** — indirect prompt injection check (Prompt Shields for documents), size limits, schema checks.
4. **Output** — groundedness check, content filters, PII masking, citation check.

Test them with synthetic attacks and the **AI Red Teaming Agent** (Foundry, PyRIT-based) before release.

## Caching

| Kind | Caches | Saves |
|---|---|---|
| Prompt caching | the long fixed prefix of the prompt (model side) | input tokens, latency |
| Semantic caching | answers for *similar* questions (embedding match, e.g. APIM semantic cache) | whole calls |
| Response caching | exact same request → same response | whole calls, deterministic tools |

## Release methods

| Method | Idea | Rollback |
|---|---|---|
| **DTAP** | Dev → Test → Acceptance → Production, gates between | redeploy previous version |
| **Blue/green** | two full environments, switch traffic at once | switch back |
| **Canary** | small % of traffic to the new version, watch metrics, grow | send the % back to 0 |

Gate releases with **automated evaluations** (eval set + thresholds per critical category) in CI/CD.

## Fine-tune or not

Try in this order: better prompt → few-shot → RAG / tools → **fine-tune** only if you need a stable style/format or a smaller
cheaper model to act like a big one (distillation). Plan the data (hundreds+ good examples) and how often to retrain
(when drift is measured, not on a fixed calendar).

## Evaluators to know (Foundry)

Agent: **intent resolution, task adherence, tool call accuracy**. RAG: **groundedness, relevance, retrieval, response completeness**.
Quality: coherence, fluency. Safety: violence, self-harm, hate, sexual, protected material, indirect attack.
Plus custom evaluators (LLM-as-judge prompts, code checks) and **human review**.
