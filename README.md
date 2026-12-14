# Azure AI-500 prep — multi-agent solutions on Azure (commands, notes, plan)

I am preparing for **Microsoft exam AI-500: Designing and Implementing Multi-Agent AI Solutions**
(certification: *Microsoft Certified: Multi-Agent AI Solutions Expert*).
This repo is my reminder: the Azure CLI / REST commands to build a small agent lab from zero,
plus my study plan, a prep tree, a cheat sheet and one note per study resource I found.

> Personal study notes, not official Microsoft material. Checked against Microsoft Learn on 2026-12-14.
> APIs in this area change fast — every note says which version it used.

## What the lab builds

```text
Entra ID: you, grp-agentlab-devs, app-agentlab-cicd (GitHub OIDC), managed identities   commands/00
rg-agentlab-dev  (region picked with commands/00b)
├─ Storage + Key Vault + Log Analytics / App Insights          commands/01
├─ Foundry resource (AIServices) + project                      commands/02
│   ├─ gpt-5-mini              (agent + knowledge base model)
│   └─ text-embedding-3-small  (index vectors + vectorizer)
├─ AI Search
│   ├─ index: searchable fields + vector field + vectorizer + semantic config   commands/03
│   ├─ knowledge source → knowledge base (Foundry IQ) → MCP endpoint            commands/04
├─ Foundry agent "policy-helper" with the knowledge base as an MCP tool         commands/05
└─ Azure Load Testing: URL test + Locust test                                    commands/06
```

```mermaid
flowchart LR
  U[user] --> A[Foundry agent<br/>gpt-5-mini]
  A -- MCP tool --> KB[Knowledge base<br/>docs-kb]
  KB --> KS[Knowledge source] --> IX[(AI Search index<br/>keywords + vectors)]
  IX -- vectorizer --> E[text-embedding-3-small]
  KB -. low effort .-> M[gpt-5-mini]
  A -. traces .-> AI[App Insights]
  LT[Azure Load Testing<br/>Locust / URL] --> APP[web app / endpoints]
```

## Start here

| | |
|---|---|
| **[INDEX.md](INDEX.md)** | every file in one list |
| **[CHEATSHEET.md](CHEATSHEET.md)** | all commands on one page, example values |
| **[exam/02-study-plan.md](exam/02-study-plan.md)** | 6-week plan |
| **[exam/03-prep-tree.md](exam/03-prep-tree.md)** | what to know, as a tree |
| **[exam/01-skills-measured.md](exam/01-skills-measured.md)** | official outline as a checklist |
| **[resources/](resources/README.md)** | one note per course / lab / guide found |

## Quick start

```bash
cp config.example.env config.env      # edit SUB, LOCATION, PREFIX, ENV
source config.env
az login && az account set -s "$SUB"
```

Then go in order:

- **00** [commands/00-entra-id-and-roles.md](commands/00-entra-id-and-roles.md) — Entra ID: users, groups, managed identities, app registrations, GitHub OIDC; **how to assign roles**; all roles of the lab in one table
- **00b** [commands/00b-choose-region.md](commands/00b-choose-region.md) — how to pick a region: residency, models, quota, services
- **01** [commands/01-resources.md](commands/01-resources.md) — resource group, storage, Key Vault, Log Analytics, App Insights
- **02** [commands/02-foundry-and-models.md](commands/02-foundry-and-models.md) — Foundry resource, project, roles, model deployments
- **03** [commands/03-ai-search-index.md](commands/03-ai-search-index.md) — AI Search, index with searchable + vector fields, vectorizer, semantic config, hybrid query
- **04** [commands/04-knowledge-base.md](commands/04-knowledge-base.md) — knowledge source, knowledge base (minimal / low), retrieve, MCP endpoint
- **05** [commands/05-agent.md](commands/05-agent.md) — roles, project connection, agent with MCP tool, chat, conversations
- **06** [commands/06-load-testing.md](commands/06-load-testing.md) — Azure Load Testing: URL test and Locust, results, low-cost tips
- **07** [commands/07-verify-and-delete.md](commands/07-verify-and-delete.md) — check everything, delete, purge
- **08** [commands/08-infrastructure-as-code.md](commands/08-infrastructure-as-code.md) — **Terraform + Bicep/ARM** for all resources and roles, data-plane settings saved as JSON → delete at night, redeploy the same setup in the morning

Each command is shown twice: a **template** with variables from `config.env`, and an **example** with real-looking values.

Extras: [classic RAG baseline with App Service](commands/extra/rag-baseline-openai-appservice.md),
[Cosmos DB for MongoDB as memory + vector index](commands/extra/cosmos-mongo-memory-and-vector-index.md),
[checks for that baseline](commands/extra/verify-rag-baseline.md), [backup script](scripts/backup.sh).

## Portable by design

Nothing lives only in the portal. Azure resources and role assignments are in [`infra/terraform`](infra/terraform) (validated)
and [`infra/bicep`](infra/bicep) (ARM). Settings inside the services — index schema, vectorizer, knowledge base, agent —
are JSON templates in [`search/`](search) and [`agent/`](agent), applied by [`scripts/apply-data-plane.sh`](scripts/apply-data-plane.sh).
So the whole lab can be deleted and brought back the same, in any subscription or region.

```bash
terraform -chdir=infra/terraform apply && bash scripts/apply-data-plane.sh   # up
terraform -chdir=infra/terraform destroy                                     # down
```

## Cost

Delete the resource group at the end of every lab day. AI Search Basic and App Service bill every hour, even idle.
Models are pay-per-token. Load tests are billed per virtual user hour, with a 10 users × 10 minutes minimum per engine.

## Requirements

- Azure CLI **2.80+** (Foundry projects); Terraform 1.6+ or Bicep for `infra/`, `az extension add -n cosmosdb-preview` for the Mongo extra
- `jq`, `curl`; Python 3 + `pip install locust` to try the Locust file locally
- Owner or User Access Administrator on the resource group (for role assignments)

## Security

No secrets, real names or IDs are in this repo. See [SECURITY.md](SECURITY.md).
