# AI-500 — skills measured (checklist)

From the [official study guide](https://learn.microsoft.com/en-us/credentials/certifications/resources/study-guides/ai-500) (updated 2026-11-30).
Tick a box when you can **explain it** and **show it** (a command, a lab, or a diagram).
`→` points to the place in this repo or a resource note.

## 1. Architect multi-agent solutions (15–20%)

### Design logical architecture
- [ ] Decompose goals into workflows, agents, and tools → [05-concept-cheatsheet](05-concept-cheatsheet.md#orchestration-patterns)
- [ ] Design workflows: agents, subagents, control loops, human-in-the-loop
- [ ] Specify agent personas, scopes, boundaries, autonomy levels, behavior guidelines
- [ ] Specify tool scopes, permission boundaries, auth methods → [commands/05-agent](../commands/05-agent.md) (`allowed_tools`, `require_approval`)
- [ ] Choose protocols: agent↔agent (A2A), agent↔tool (MCP) → [05-concept-cheatsheet](05-concept-cheatsheet.md#mcp-vs-a2a)
- [ ] Controls for human-AI experience (HAX) and responsible AI
- [ ] Short-term and long-term memory, context sharing → [05-concept-cheatsheet](05-concept-cheatsheet.md#memory-tiers)
- [ ] Match task demands to model families → [commands/02](../commands/02-foundry-and-models.md#exam-notes)

### Specify technology components
- [ ] Integration components: agent↔agent, agent↔tool, agent↔knowledge routing
- [ ] Zero Trust: per-agent identity, no lateral movement, compliance mapping → [commands/00](../commands/00-entra-id-and-roles.md#exam-notes)
- [ ] Multi-tier state: session / shared team / long-term semantic memory, lifecycle, tenant isolation → Cosmos DB ([extra/cosmos](../commands/extra/cosmos-mongo-memory-and-vector-index.md))
- [ ] Compute: scale, reliability, cost (Foundry hosted agents, Container Apps, Functions, App Service)
- [ ] Observability: cross-service trace correlation, structured logs of reasoning paths, agent replay
- [ ] Monitoring: cross-agent coordination, drift and quality regression, auto-remediation
- [ ] Dev tools for SDLC: dev containers, VS Code extensions, CLI, dependency management, AI instructions files

## 2. Develop multi-agent solutions in Azure (30–35%)

### Advanced prompt engineering
- [ ] Few-shot examples, dynamic context injection, defensive guidelines, prompt lifecycle (versions)
- [ ] Context-aware multi-agent behaviors
- [ ] Fine-tuning strategy: data and how often → [05-concept-cheatsheet](05-concept-cheatsheet.md#fine-tune-or-not)

### Memory, context, knowledge
- [ ] Context management in one agent and between agents: accumulate, retrieve, inject, **compact**
- [ ] Memory strategies: security, compliance, lifecycle, storage, sessions
- [ ] Multi-agent RAG: chunking, embedding quality, retrieval precision → [commands/03](../commands/03-ai-search-index.md)
- [ ] Knowledge for many agents: search, RAG, MCP sources, semantic search → [commands/04](../commands/04-knowledge-base.md)

### Tool ecosystems
- [ ] Function calling, specified tool use, dynamic tool use
- [ ] Build MCP servers and clients with **Azure Functions, Logic Apps, API Management**
- [ ] Tool error handling and fallbacks
- [ ] Validate tool results

### Orchestration
- [ ] Patterns: hub-and-spoke, sequential, parallel, peer-to-peer, orchestrator-subagent
- [ ] Human-in-the-loop: approvals, overrides, edge cases
- [ ] Caching: prompt, semantic, response
- [ ] Control spawning, batching, concurrency
- [ ] Bring existing agents in securely with **A2A** and/or **MCP**
- [ ] Frameworks: **Agent Framework, LangChain, LangGraph**
- [ ] Hugging Face Transformers for advanced capabilities
- [ ] Middleware: logging, authorization, exception handling

## 3. Evaluate, optimize, and monitor (20–25%)

### Evaluation
- [ ] Human review process for evaluation in Foundry
- [ ] Evaluations for memory, knowledge, tools, prompts (task adherence, tool call accuracy, intent resolution, groundedness…)

### Optimize
- [ ] Task duration: parallelism, rate limits → [commands/06](../commands/06-load-testing.md)
- [ ] Context window problems: **sliding-window amnesia, summary drift, vector-only recall, entity continuity**
- [ ] Continuous improvement: LLM-as-a-judge, synthetic data, semantic optimization loops, user feedback

### Observability
- [ ] Reliability: agent health, workflow failures, trace correlation, drift, regression, remediation
- [ ] Availability, performance, SLA → [commands/00b](../commands/00b-choose-region.md) (regions, failover)
- [ ] Token use: limits, loop controls, tool-call budgets
- [ ] Cost: usage, quotas, allocations, chargebacks
- [ ] Tracing in Foundry: tokens, prompts, correlation IDs, alerts → [commands/01 §4](../commands/01-resources.md)

## 4. Secure, govern, and deploy (20–25%)

### Security
- [ ] Identity-based access, network boundaries, policies, RBAC → [commands/00](../commands/00-entra-id-and-roles.md)
- [ ] Auth flows: user impersonation, **on-behalf-of**, API keys, OAuth 2.0 → [commands/00 §3–4](../commands/00-entra-id-and-roles.md), [05-concepts](05-concept-cheatsheet.md#auth-flows)
- [ ] Key Vault: secrets, certificates, rotation, RBAC to secrets, encryption
- [ ] Shift-left: **AI Red Teaming Agent** in Foundry

### Guardrails
- [ ] Guardrails at 4 points: user input, tool call, tool response, output
- [ ] Custom guardrails for the domain
- [ ] Test guardrails, incl. synthetic data

### Deploy
- [ ] Release methods: **DTAP, blue/green, canary**
- [ ] Multi-environment releases, rollback, rollout → [commands/08](../commands/08-infrastructure-as-code.md) (workspaces, what-if, redeploy)
- [ ] Tests: unit, regression, integration, automated evaluations
- [ ] CI/CD with infrastructure as code → [commands/08](../commands/08-infrastructure-as-code.md), `infra/`
