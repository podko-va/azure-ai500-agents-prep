# Index — every file in this repo

Updated 2026-12-14. Grouped by purpose. Order = the order to read.

## Start

- [README.md](README.md) — Azure AI-500 prep — multi-agent solutions on Azure (commands, notes, plan)
- [CHEATSHEET.md](CHEATSHEET.md) — Cheat sheet — all commands on one page
- [config.example.env](config.example.env)

## Commands (build the lab)

- [commands/00-entra-id-and-roles.md](commands/00-entra-id-and-roles.md) — 00 — Entra ID identities and role assignments (RBAC)
- [commands/00b-choose-region.md](commands/00b-choose-region.md) — 00b — How to choose a region
- [commands/01-resources.md](commands/01-resources.md) — 01 — Base resources (login, resource group, storage, Key Vault, logs)
- [commands/02-foundry-and-models.md](commands/02-foundry-and-models.md) — 02 — Foundry resource, project and model deployments
- [commands/03-ai-search-index.md](commands/03-ai-search-index.md) — 03 — Azure AI Search: service + index (searchable fields + vectors + vectorizer + semantic)
- [commands/04-knowledge-base.md](commands/04-knowledge-base.md) — 04 — Foundry IQ: knowledge source + knowledge base (agentic retrieval)
- [commands/05-agent.md](commands/05-agent.md) — 05 — Foundry agent with the knowledge base as an MCP tool
- [commands/06-load-testing.md](commands/06-load-testing.md) — 06 — Azure Load Testing (URL test and Locust), low cost
- [commands/07-verify-and-delete.md](commands/07-verify-and-delete.md) — 07 — Check everything, then delete
- [commands/08-infrastructure-as-code.md](commands/08-infrastructure-as-code.md) — 08 — Infrastructure as code: delete everything, deploy it back the same

## Commands — extras

- [commands/extra/cosmos-mongo-memory-and-vector-index.md](commands/extra/cosmos-mongo-memory-and-vector-index.md) — Cosmos DB for MongoDB (vCore): create, copy data from another Mongo, add a vector index
- [commands/extra/rag-baseline-openai-appservice.md](commands/extra/rag-baseline-openai-appservice.md) — Extra — RAG baseline: OpenAI, Search, App Service (classic way)
- [commands/extra/verify-rag-baseline.md](commands/extra/verify-rag-baseline.md) — Check that everything works

## Exam prep

- [exam/00-exam-facts.md](exam/00-exam-facts.md) — AI-500 — exam facts
- [exam/01-skills-measured.md](exam/01-skills-measured.md) — AI-500 — skills measured (checklist)
- [exam/02-study-plan.md](exam/02-study-plan.md) — My AI-500 study plan (6 weeks, ~8 h a week)
- [exam/03-prep-tree.md](exam/03-prep-tree.md) — Prep tree
- [exam/04-tips-and-traps.md](exam/04-tips-and-traps.md) — Tips and traps
- [exam/05-concept-cheatsheet.md](exam/05-concept-cheatsheet.md) — Concept cheat sheet (the lists the exam loves)
- [exam/my-questions.md](exam/my-questions.md) — My own practice questions

## Resources (one note per finding)

- [resources/01-official-exam-page.md](resources/01-official-exam-page.md) — AI-500 exam page
- [resources/02-official-study-guide.md](resources/02-official-study-guide.md) — AI-500 study guide (skills measured)
- [resources/03-official-course-ai-500t00.md](resources/03-official-course-ai-500t00.md) — Course AI-500T00 — Design and implement multi-agent AI solutions
- [resources/04-official-path-1-architect.md](resources/04-official-path-1-architect.md) — Learning path 1 — Architect production-grade multi-agent AI solutions in Azure
- [resources/05-official-path-2-build.md](resources/05-official-path-2-build.md) — Learning path 2 — Build production-grade multi-agent capabilities with Microsoft Foundry
- [resources/06-official-path-3-deploy-govern.md](resources/06-official-path-3-deploy-govern.md) — Learning path 3 — Deploy and govern enterprise agentic AI solutions on Azure
- [resources/07-official-path-4-monitor-evaluate.md](resources/07-official-path-4-monitor-evaluate.md) — Learning path 4 — Monitor, evaluate, and operate multi-agent AI solutions in Azure
- [resources/08-official-exam-sandbox.md](resources/08-official-exam-sandbox.md) — Exam sandbox (try the exam UI)
- [resources/09-official-arch-multi-agent-workflow.md](resources/09-official-arch-multi-agent-workflow.md) — Reference architecture — multiple-agent workflow automation with Agent Framework
- [resources/10-official-arch-agent-design-patterns.md](resources/10-official-arch-agent-design-patterns.md) — AI agent orchestration patterns (Architecture Center)
- [resources/11-official-foundry-iq-agent-pipeline.md](resources/11-official-foundry-iq-agent-pipeline.md) — Tutorial — connect a Foundry agent to a search knowledge base (Foundry IQ + MCP)
- [resources/12-official-agent-framework-and-foundry-docs.md](resources/12-official-agent-framework-and-foundry-docs.md) — Microsoft Agent Framework + Microsoft Foundry docs
- [resources/13-official-load-testing-docs.md](resources/13-official-load-testing-docs.md) — Azure Load Testing — CLI and YAML reference
- [resources/20-lab-mslearn-ai-agents.md](resources/20-lab-mslearn-ai-agents.md) — Lab — MicrosoftLearning mslearn-ai-agents (11 exercises)
- [resources/21-lab-ai-agents-for-beginners.md](resources/21-lab-ai-agents-for-beginners.md) — Course — microsoft/ai-agents-for-beginners (18 lessons)
- [resources/22-lab-multi-agent-accelerator.md](resources/22-lab-multi-agent-accelerator.md) — Solution accelerator — Multi-Agent Custom Automation Engine
- [resources/30-guide-sifatnotes.md](resources/30-guide-sifatnotes.md) — Community guide — sifatnotes AI-500 study guide
- [resources/31-guide-cterpening.md](resources/31-guide-cterpening.md) — Community guide — Certification Study Library (cterpening)
- [resources/32-guide-examos.md](resources/32-guide-examos.md) — Community guide — ExamOS AI-500 study guide
- [resources/33-guide-howtoai.md](resources/33-guide-howtoai.md) — Community guide — HOW TO // AI (David Davis)
- [resources/34-guide-msfthub.md](resources/34-guide-msfthub.md) — Resource hub — msfthub AI-500 page
- [resources/35-videos.md](resources/35-videos.md) — Videos — Agent Framework, Foundry IQ, MCP, A2A
- [resources/36-practice-tests-paid.md](resources/36-practice-tests-paid.md) — Practice tests (paid, third-party)
- [resources/README.md](resources/README.md) — Resources — one note per finding

## Templates and scripts

- [search/index.json](search/index.json)
- [search/knowledge-source.json](search/knowledge-source.json)
- [search/knowledge-base.minimal.json](search/knowledge-base.minimal.json)
- [search/knowledge-base.low.json](search/knowledge-base.low.json)
- [agent/agent.json](agent/agent.json)
- [agent/kb-connection.json](agent/kb-connection.json)
- [loadtest/requests.json](loadtest/requests.json)
- [loadtest/url-test.yaml](loadtest/url-test.yaml)
- [loadtest/locustfile.py](loadtest/locustfile.py)
- [loadtest/locust-test.yaml](loadtest/locust-test.yaml)
- [mongo/create-vector-index.js](mongo/create-vector-index.js)
- [mongo/vector-query.js](mongo/vector-query.js)
- [scripts/backup.sh](scripts/backup.sh)
- [scripts/apply-data-plane.sh](scripts/apply-data-plane.sh)
- [scripts/export-data-plane.sh](scripts/export-data-plane.sh)

## Infrastructure as code

- [infra/terraform/main.tf](infra/terraform/main.tf) — resources + roles (azurerm + azapi), with versions.tf, variables.tf, outputs.tf
- [infra/terraform/terraform.tfvars.example](infra/terraform/terraform.tfvars.example)
- [infra/bicep/main.bicep](infra/bicep/main.bicep) — same in Bicep (ARM)
- [infra/bicep/main.bicepparam](infra/bicep/main.bicepparam)

## Prep tree (short)

See [exam/03-prep-tree.md](exam/03-prep-tree.md) for the full tree.

```text
AI-500
├── 1 Architect 15–20% ........ patterns, MCP vs A2A, memory tiers, zero trust
├── 2 Develop 30–35% .......... prompts, context, RAG (commands/03–04), tools + agent (05), orchestration
├── 3 Evaluate/monitor 20–25%  evals, context failures, tracing (01), tokens/cost, load (06)
└── 4 Secure/deploy 20–25% .... Entra ID + roles (00), Key Vault, guardrails, red teaming, regions (00b), IaC (08), CI/CD
```
