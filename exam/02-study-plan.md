# My AI-500 study plan (6 weeks, ~8 h a week)

Why 6 weeks: two community guides (ExamOS, HOW TO // AI) both suggest 6 weeks for people who already build agents;
add 2 weeks if production agents are new to you.

Every week has three parts:
1. **Read** — the Microsoft Learn path for the domain ([resources](../resources/)).
2. **Build** — run the commands in [`commands/`](../commands/) and one lab.
3. **Prove** — tick boxes in [01-skills-measured.md](01-skills-measured.md) and write 5 own questions in [my-questions.md](my-questions.md).

Rule: **the lab resources must be deleted at the end of each build day** ([commands/07](../commands/07-verify-and-delete.md)). AI Search Basic bills every hour.

| Week | Domain | Read | Build (this repo) | Lab |
|---|---|---|---|---|
| 0 (2 days) | setup | exam facts, study guide, sandbox | `config.env`, `commands/01` | — |
| 1 | 1. Architect | Path 1 (orchestration, task decomposition, A2A), agent design patterns | draw 2 architectures: hub-and-spoke vs orchestrator-subagent | beginners 03, 07, 08 |
| 2 | 2. Develop — RAG + knowledge | Path 2 (RAG with AI Search, memory with Cosmos DB) | `commands/02`, `03`, `04`: index with searchable + vector fields + vectorizer, KB, retrieve | mslearn 04 (Foundry IQ), beginners 05 |
| 3 | 2. Develop — tools + orchestration | Path 2 (prompting, MCP tools), Agent Framework docs | `commands/05`: agent + KB MCP tool; one MCP server on Azure Functions | mslearn 02, 03, 06, 07, 08, 09 (A2A) |
| 4 | 3. Evaluate + monitor | Path 4 (OpenTelemetry, evaluation, cost, HITL, incidents) | App Insights tracing, a Foundry evaluation run, `commands/06` load test | beginners 10, 12, 13 |
| 5 | 4. Secure + deploy | Path 3 (CI/CD, zero trust, content safety, lifecycle) | roles with managed identities only, Key Vault, red teaming agent scan, GitHub Actions with eval gate | beginners 06, 18 |
| 6 | review | study guide again, [04-tips](04-tips-and-traps.md), [05-concepts](05-concept-cheatsheet.md) | rebuild everything from the [CHEATSHEET](../CHEATSHEET.md) in < 1 hour, then delete | cterpening concept checks (44), sandbox |

## Daily rhythm (work days)

- 30 min: read one Learn module or doc page.
- 30 min: hands-on (one command block or one lab step).
- 5 min: write one line in the log below: what I did, what surprised me.

## Before booking the exam

- [ ] Every box in 01-skills-measured.md is ticked or has a note.
- [ ] I can draw the lab architecture from memory: agent → MCP → KB → KS → index → vectorizer → embedding model.
- [ ] I can say for each role in the roles table who gets it and why.
- [ ] I know the 5 orchestration patterns, 4 auth flows, 3 memory tiers, 4 context failures, 3 release methods.
- [ ] AI-103 is done (needed for the certification).
- [ ] Practice assessment is out? If yes, score 80%+ twice.

## Log

| Date | Did | Note |
|---|---|---|
| 2026-12-14 | made this repo, read the study guide | no official practice test yet |
