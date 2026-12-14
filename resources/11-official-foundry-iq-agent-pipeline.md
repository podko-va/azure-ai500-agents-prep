# Tutorial — connect a Foundry agent to a search knowledge base (Foundry IQ + MCP)

| | |
|---|---|
| Type | official docs |
| Source / trust | Microsoft |
| Exam domains | 2 |
| Checked | 2026-12-14 |

## Links

- https://learn.microsoft.com/en-us/azure/search/agentic-retrieval-how-to-create-pipeline
- https://learn.microsoft.com/en-us/azure/search/agentic-retrieval-how-to-create-knowledge-base
- https://learn.microsoft.com/en-us/azure/search/agentic-retrieval-how-to-retrieve

## What it is

End-to-end: knowledge source → knowledge base → project connection (RemoteTool, project managed identity) →
agent with MCPTool(knowledge_base_retrieve). Lists all roles.

## How I use it

This is commands/04 + 05 of this repo. The doc shows Python; this repo shows REST/CLI.

## Key points

- GA api-version 2026-10-01; preview 2026-11-01-preview.
- Minimal effort needs no model and rejects 'messages'.
- gpt-4o / gpt-4.1 are deprecated for knowledge bases.

## My notes

- 
