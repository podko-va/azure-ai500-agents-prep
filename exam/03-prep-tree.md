# Prep tree

What to know, as a tree. Leaves are things to practice. Numbers = exam domain.

```mermaid
mindmap
  root((AI-500))
    1 Architect 15-20%
      Decompose goal
        workflows
        agents and subagents
        tools
      Patterns
        hub-and-spoke
        sequential
        parallel
        peer-to-peer
        orchestrator-subagent
      Protocols
        MCP agent to tool
        A2A agent to agent
      Memory tiers
        session
        shared team
        long-term semantic
      Zero Trust
        per-agent identity
        least privilege tools
      Observability design
    2 Develop 30-35%
      Prompts
        few-shot
        dynamic context
        defensive rules
        versions
      Context
        accumulate
        inject
        compact
      RAG
        chunking
        embeddings
        hybrid + semantic
        Foundry IQ KB
      Tools
        function calling
        MCP on Functions / Logic Apps / APIM
        errors and fallbacks
        validate results
      Orchestration
        Agent Framework
        LangGraph
        HITL approvals
        caching
        concurrency limits
    3 Evaluate and monitor 20-25%
      Evaluations
        human review in Foundry
        LLM as judge
        synthetic data
      Context failures
        sliding-window amnesia
        summary drift
        vector-only recall
        entity continuity
      Tracing
        OpenTelemetry
        App Insights
        correlation IDs
      Tokens and cost
        quotas
        loop limits
        chargebacks
      Load
        rate limits
        Azure Load Testing
    4 Secure and deploy 20-25%
      Identity
        managed identity
        on-behalf-of
        OAuth 2.0
        RBAC
      Key Vault
      Guardrails
        input
        tool call
        tool response
        output
      Red Teaming Agent
      Release
        DTAP
        blue/green
        canary
        rollback
      CI/CD
        IaC
        eval gates
```

## Same tree as text (with where to practice)

```text
AI-500
├── 1. Architect (15–20%)
│   ├── decompose goal → workflows / agents / tools ............ exam/05 §patterns, beginners 07–08
│   ├── orchestration patterns (5) ............................. exam/05 §patterns, Path 1
│   ├── protocols: MCP (tools) vs A2A (agents) ................. exam/05 §mcp-vs-a2a, mslearn 03, 09
│   ├── memory tiers: session / team / long-term ............... exam/05 §memory, commands/extra/cosmos
│   ├── zero trust: per-agent identity, scoped tools ........... commands/05 §roles
│   └── observability + dev tooling design ..................... commands/01 §4
├── 2. Develop (30–35%)  ← biggest part
│   ├── prompts: few-shot, dynamic context, defensive, versions  Path 2 m1
│   ├── context: accumulate / retrieve / inject / compact ...... beginners 12, 13
│   ├── RAG
│   │   ├── index: searchable fields + vector + vectorizer ..... commands/03, search/index.json
│   │   ├── hybrid + semantic ranker ........................... commands/03 §5
│   │   └── Foundry IQ knowledge base + MCP endpoint ........... commands/04, mslearn 04
│   ├── tools: functions, MCP servers (Functions/Logic Apps/APIM) mslearn 02–03, Path 2 m2
│   ├── agent with tools ....................................... commands/05
│   └── orchestration: Agent Framework, LangGraph, HITL, caching mslearn 06–09, beginners 14
├── 3. Evaluate / optimize / monitor (20–25%)
│   ├── evaluations: human review, LLM-as-judge, synthetic data  Path 4 m2
│   ├── 4 context failures ..................................... exam/05 §context-failures
│   ├── tracing: OpenTelemetry → App Insights .................. commands/01 §4, Path 4 m1
│   ├── tokens, quotas, cost ................................... commands/02 §4, Path 4 m3
│   └── load + rate limits ..................................... commands/06 (Locust / URL)
└── 4. Secure / govern / deploy (20–25%)
    ├── identity: Entra ID, MI, OBO, OAuth, RBAC ............... commands/00, Path 3 m2
    ├── regions: residency, quota, failover .................... commands/00b
    ├── Key Vault: secrets, rotation ........................... commands/01 §3
    ├── guardrails at 4 points + red teaming agent ............. Path 3 m3, beginners 06, 18
    └── release: DTAP / blue-green / canary, CI/CD, IaC ........ Path 3 m1, commands/08 (Terraform, Bicep)
```
