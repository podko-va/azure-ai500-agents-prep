# Security

This repo holds study notes and templates only. It has **no secrets, no real resource names and no real IDs**.

- All names are examples (`agentlab`, `rg-agentlab-dev`, `contoso.com`). All GUIDs are either placeholders
  (`00000000-…`, `11111111-…`) or public Azure built-in role IDs, which are the same in every tenant.
- Tokens in examples are cut (`eyJ0eXAi...`) and are not real.
- Files that can hold real values are git-ignored: `config.env`, `*.tfvars`, `*.tfstate`, `state/`, backups, load test results.
- The templates use **managed identities and RBAC** instead of keys wherever the service allows it.

## If you use these templates

- Put your values in `config.env` / `terraform.tfvars` (ignored by git), never in the tracked files.
- Keep Terraform state in a remote backend with access control, not in git.
- Keep `state/` exports (they contain real names and IDs) in a private repo.
- Before you push your own fork: `git grep -nE "AccountKey=|sig=|BEGIN .*PRIVATE KEY|api-key: [A-Za-z0-9]{20}"`.

## Reporting

Found something sensitive or unsafe here? Please open a private report:
**Security → Report a vulnerability** on this repo (GitHub private vulnerability reporting). Please don't open a public issue for it.
