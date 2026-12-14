# Tips and traps

Collected from the community guides in [`../resources/`](../resources/) plus my own lab lessons.
Each tip says where it came from. Community guides are not Microsoft; some are AI-assisted. Check before trusting.

## How the exam asks

- **Scenarios, not definitions.** Read the whole scenario before picking an architecture. Look for the one word that decides:
  "least cost", "least code", "data must stay in EU", "a person must approve". *(sifatnotes, ExamOS)*
- **Split architecture vs implementation questions.** "Which design" ≠ "which setting". *(sifatnotes)*
- **Use Learn in the split screen for lookups only.** The clock runs. *(HOW TO // AI)*
- **No guessing penalty.** Answer everything. *(HOW TO // AI)*

## Traps by domain

### Architect
- Agents with **overlapping responsibilities** = a wrong answer smell. Each agent: one clear scope. *(sifatnotes)*
- Too many **tool permissions** = wrong. Pick the option with scoped tools and least privilege. *(sifatnotes)*
- Keep **three state tiers** apart: session state, shared team state, long-term semantic memory. *(ExamOS)*
- A **thread or user ID is not authentication.** Build storage keys from the authenticated tenant + user. *(cterpening)*

### Develop
- Know the **five orchestration patterns** and which one fits a scenario. *(ExamOS)*
- **Post-filtering can miss results** (top-k is cut before the filter). Filter by trusted identity in the query, and test recall
  as well as isolation. *(cterpening)*
- **LangGraph checkpoints do not give exactly-once writes.** After an interrupt a node runs again from its start → make
  external writes idempotent. *(cterpening)*
- **Missing vectorizer = silent keyword-only** retrieval for text-only callers. Check the index JSON after every re-create. *(my lab)*
- **Vectors can not be exported** when `retrievable: false`. To copy an index, re-embed with the same model. *(my lab)*

### Evaluate and monitor
- Weigh **quality and operations metrics together**, not just the final text score. *(sifatnotes)*
- **An average hides failures.** 95% overall can mean 60% on critical cases → that should fail a release gate. *(cterpening)*
- Know the **four context-window failures** by name: sliding-window amnesia, summary drift, vector-only recall, entity continuity. *(ExamOS, study guide)*
- LLM judges must read the **same text the user saw** (final answer span), not an earlier step. *(my lab)*

### Secure, govern, deploy
- The four **auth flows** are different trust relationships: on-behalf-of, user impersonation, API keys, OAuth 2.0. *(ExamOS)*
- **Guardrails only cover the paths they are attached to.** A generic MCP tool is not covered by default. *(cterpening)*
- **One red-team pass is not full coverage.** Record what was tested. *(cterpening)*
- **Human-in-the-loop** for sensitive actions (pay, delete, send). *(sifatnotes)*
- **Deploy = test + rollout + monitor + rollback.** An answer without rollback is usually wrong. *(sifatnotes, ExamOS)*
- **Apps get a query key or a reader role, never the admin key.** A write with it must return 403. *(my lab)*
- **Contributor can't assign roles.** Owner or User Access Administrator can. *(my lab)*

## My lab lessons that map to exam skills

| Lesson | Skill |
|---|---|
| Re-create index → vectorizer gone, no error | monitoring quality regression, IaC |
| Key Vault reference stuck on `AccessToKeyVaultDenied` → change any app setting to make App Service check again | secrets management |
| Role assignment works only after a few minutes | RBAC, deployment scripts need retries |
| Soft-deleted Foundry / Key Vault hold the name 48 h / 7–90 days | release / rollback planning |
| Load test min charge = 10 VU × 10 min per engine | cost management |
