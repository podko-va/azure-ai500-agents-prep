# 00 — Entra ID identities and role assignments (RBAC)

Everything in this lab talks with **identities and roles, not keys**. This note is the reference for
"who is who" and "how to give a role". Other notes link here.

Exam link: *Secure, govern, and deploy* → identity-based access, RBAC, auth flows (OBO, OAuth 2.0),
Zero Trust with per-agent identity.

## Who can be an identity

| Kind | What it is | Lab example | Get its object ID |
|---|---|---|---|
| User | a person in Entra ID | you | `az ad signed-in-user show --query id -o tsv` |
| Group | many users; give roles to groups, not people | `grp-agentlab-devs` | `az ad group show -g grp-agentlab-devs --query id -o tsv` |
| App registration + service principal | an app (CI/CD, an API, a backend) | `app-agentlab-cicd` | `az ad sp show --id <appId> --query id -o tsv` |
| System-assigned managed identity | identity that lives and dies with one resource | search service, Foundry project, web app | `az search service show ... --query identity.principalId` |
| User-assigned managed identity | stand-alone identity you attach to many resources | `id-agentlab-dev` | `az identity show ... --query principalId` |
| Agent identity (Entra Agent ID) | identity per agent, made by Foundry | each Foundry agent | Foundry portal / Entra admin center (preview) |

**Object ID ≠ app (client) ID.** Role assignments use the **object ID** (principal ID).
An app registration has an `appId`; its service principal has its own object `id`.

## 1. Users and groups

Template:
```bash
ME=$(az ad signed-in-user show --query id -o tsv)
OTHER=$(az ad user show --id "dev@contoso.com" --query id -o tsv)

az ad group create --display-name "grp-$PREFIX-devs" --mail-nickname "grp-$PREFIX-devs"
GROUP=$(az ad group show -g "grp-$PREFIX-devs" --query id -o tsv)
az ad group member add --group "$GROUP" --member-id "$OTHER"
az ad group member list --group "$GROUP" --query "[].userPrincipalName" -o tsv
```
Example:
```bash
az ad group create --display-name grp-agentlab-devs --mail-nickname grp-agentlab-devs
az ad group member add --group grp-agentlab-devs --member-id 44444444-5555-6666-7777-888888888888
```
Creating groups and app registrations needs Entra rights (e.g. *Groups Administrator*, *Application Developer*),
not Azure RBAC. In a company tenant you may have to ask IT.

## 2. Managed identities

System-assigned (turned on at create time in the other notes):
```bash
# Foundry resource: --assign-identity          (commands/02)
# AI Search:        --identity-type SystemAssigned   (commands/03)
# Web app:
az webapp identity assign -n app-agentlab-dev-01 -g rg-agentlab-dev
```

User-assigned (one identity for several resources, survives re-creating them):

Template:
```bash
az identity create -n "id-$PREFIX-$ENV" -g "$RG" -l "$LOCATION"
UAMI_ID=$(az identity show -n "id-$PREFIX-$ENV" -g "$RG" --query id -o tsv)
UAMI_PRINCIPAL=$(az identity show -n "id-$PREFIX-$ENV" -g "$RG" --query principalId -o tsv)
az webapp identity assign -n "$APP" -g "$RG" --identities "$UAMI_ID"
```
Example:
```bash
az identity create -n id-agentlab-dev -g rg-agentlab-dev -l eastus2
az webapp identity assign -n app-agentlab-dev-01 -g rg-agentlab-dev \
  --identities /subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-agentlab-dev/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-agentlab-dev
```
With a user-assigned identity the app must say which one to use (`AZURE_CLIENT_ID=<clientId>` for `DefaultAzureCredential`).

## 3. App registration for CI/CD — no secrets (GitHub OIDC)

Template:
```bash
APP_ID=$(az ad app create --display-name "app-$PREFIX-cicd" --query appId -o tsv)
az ad sp create --id "$APP_ID"
SP=$(az ad sp show --id "$APP_ID" --query id -o tsv)

az ad app federated-credential create --id "$APP_ID" --parameters '{
  "name": "github-main",
  "issuer": "https://token.actions.githubusercontent.com",
  "subject": "repo:<github-user>/<repo>:ref:refs/heads/main",
  "audiences": ["api://AzureADTokenExchange"] }'
```
Example:
```bash
az ad app create --display-name app-agentlab-cicd --query appId -o tsv      # → 99999999-aaaa-bbbb-cccc-dddddddddddd
az ad sp create --id 99999999-aaaa-bbbb-cccc-dddddddddddd
az ad app federated-credential create --id 99999999-aaaa-bbbb-cccc-dddddddddddd --parameters '{
  "name": "github-main", "issuer": "https://token.actions.githubusercontent.com",
  "subject": "repo:my-user/azure-ai500-agents-prep:ref:refs/heads/main", "audiences": ["api://AzureADTokenExchange"] }'
```
In GitHub Actions: `azure/login@v2` with `client-id`, `tenant-id`, `subscription-id` — no password stored anywhere.
Old way (avoid): `az ad app credential reset --id <appId> --years 1` makes a client secret you must rotate.

## 4. App registration for an API (on-behalf-of)

For OBO the backend API needs its own app registration that **exposes a scope** (e.g. `api://<appId>/access_as_user`);
the front end asks the user for that scope, and the backend exchanges the user token for a token to Search / Graph
**as the user**. So the agent only sees what that user may see.

```bash
API_APP_ID=$(az ad app create --display-name app-agentlab-api --sign-in-audience AzureADMyOrg --query appId -o tsv)
az ad app update --id "$API_APP_ID" --identifier-uris "api://$API_APP_ID"
az ad sp create --id "$API_APP_ID"
# Add the scope "access_as_user": portal → App registrations → app-agentlab-api → Expose an API → Add a scope
```

## 5. Assign a role — the one command

```bash
az role assignment create --assignee-object-id <objectId> --assignee-principal-type <User|Group|ServicePrincipal> \
  --role "<role name or GUID>" --scope <resource ID>
```
- `--assignee-object-id` + `--assignee-principal-type` works right after the identity is created
  (plain `--assignee` does a Graph lookup and can fail on brand-new identities).
- Managed identities and app service principals are `ServicePrincipal`.
- Needs **Owner**, **User Access Administrator** or **Role Based Access Control Administrator** on the scope.
  Contributor can not assign roles.
- A new assignment can take up to ~10 minutes to work. A 403 right after is normal.

Scopes, from wide to narrow (pick the narrowest that works):
```text
/subscriptions/<sub>
/subscriptions/<sub>/resourceGroups/rg-agentlab-dev
/subscriptions/<sub>/resourceGroups/rg-agentlab-dev/providers/Microsoft.Search/searchServices/srch-agentlab-dev-01
/subscriptions/<sub>/resourceGroups/rg-agentlab-dev/providers/Microsoft.CognitiveServices/accounts/aif-agentlab-dev-01/projects/proj-agentlab-dev
/subscriptions/<sub>/resourceGroups/rg-agentlab-dev/providers/Microsoft.KeyVault/vaults/kv-agentlab-dev-01/secrets/search-query-key
```

Get resource IDs:
```bash
az group show -n rg-agentlab-dev --query id -o tsv
az search service show -n srch-agentlab-dev-01 -g rg-agentlab-dev --query id -o tsv
az cognitiveservices account show -n aif-agentlab-dev-01 -g rg-agentlab-dev --query id -o tsv
az cognitiveservices account project show -n aif-agentlab-dev-01 -g rg-agentlab-dev --project-name proj-agentlab-dev --query id -o tsv
az keyvault show -n kv-agentlab-dev-01 --query id -o tsv
az storage account show -n stagentlabdev01 -g rg-agentlab-dev --query id -o tsv
```

### Examples (one per kind of identity)

User → group of developers can use Foundry:
```bash
az role assignment create --assignee-object-id 55555555-6666-7777-8888-999999999999 --assignee-principal-type Group \
  --role "Foundry User" \
  --scope /subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-agentlab-dev/providers/Microsoft.CognitiveServices/accounts/aif-agentlab-dev-01
```

Managed identity → search service can call the embedding model:
```bash
az role assignment create --assignee-object-id 22222222-3333-4444-5555-666666666666 --assignee-principal-type ServicePrincipal \
  --role "Cognitive Services OpenAI User" \
  --scope /subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-agentlab-dev/providers/Microsoft.CognitiveServices/accounts/aif-agentlab-dev-01
```

CI/CD service principal → can deploy into one resource group only:
```bash
az role assignment create --assignee-object-id aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee --assignee-principal-type ServicePrincipal \
  --role "Contributor" \
  --scope /subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-agentlab-dev
```

Web app → read **one** secret only (narrowest scope):
```bash
az role assignment create --assignee-object-id 77777777-8888-9999-aaaa-bbbbbbbbbbbb --assignee-principal-type ServicePrincipal \
  --role "Key Vault Secrets User" \
  --scope /subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-agentlab-dev/providers/Microsoft.KeyVault/vaults/kv-agentlab-dev-01/secrets/search-query-key
```

## 6. All role assignments in this lab

| # | Who (identity) | Role | Scope | Why | Step |
|---|---|---|---|---|---|
| 1 | you | Storage Blob Data Contributor | storage account | upload docs with `--auth-mode login` | 01 |
| 2 | you | Key Vault Secrets Officer | Key Vault | write secrets | 01 |
| 3 | you / dev group | Foundry User | Foundry resource | use deployments, create agents | 02 |
| 4 | you | Foundry Project Manager | Foundry resource | create project connections | 05 |
| 5 | you | Search Service Contributor | search service | create index, KS, KB | 03 |
| 6 | you | Search Index Data Contributor | search service | upload documents | 03 |
| 7 | you | Search Index Data Reader | search service | query with a token | 03 |
| 8 | search MI | Cognitive Services OpenAI User | Foundry resource | vectorizer + KB model calls | 03 |
| 9 | search MI | Cognitive Services User | Foundry resource | knowledge base for agents | 05 |
| 10 | project MI | Search Index Data Reader | search service | agent's MCP tool reads the KB | 05 |
| 11 | web app MI | Key Vault Secrets User | Key Vault (or one secret) | Key Vault references in app settings | extra |
| 12 | web app MI | Search Index Data Reader | search service | app queries without a key | extra |
| 13 | load test MI | Key Vault Secrets User | Key Vault | `--secret` in load tests | 06 |
| 14 | CI/CD SP | Contributor (+ Role Based Access Control Administrator if it assigns roles) | resource group | deploy from GitHub Actions | 00 §3 |

The script version of rows 8–10 (the three that make the agent work):
```bash
SEARCH_MI=$(az search service show -n "$SEARCH" -g "$RG" --query identity.principalId -o tsv)
PROJECT_MI=$(az cognitiveservices account project show -n "$FOUNDRY" -g "$RG" --project-name "$PROJECT" --query identity.principalId -o tsv)
FOUNDRY_ID=$(az cognitiveservices account show -n "$FOUNDRY" -g "$RG" --query id -o tsv)
SEARCH_ID=$(az search service show -n "$SEARCH" -g "$RG" --query id -o tsv)

az role assignment create --assignee-object-id "$SEARCH_MI"  --assignee-principal-type ServicePrincipal --role "Cognitive Services OpenAI User" --scope "$FOUNDRY_ID"
az role assignment create --assignee-object-id "$SEARCH_MI"  --assignee-principal-type ServicePrincipal --role "Cognitive Services User"        --scope "$FOUNDRY_ID"
az role assignment create --assignee-object-id "$PROJECT_MI" --assignee-principal-type ServicePrincipal --role "Search Index Data Reader"      --scope "$SEARCH_ID"
```

## 7. Check, find, remove

```bash
# what can this identity do?
az role assignment list --assignee <objectId> --all -o table

# who has access to this resource? (include roles inherited from RG / subscription)
az role assignment list --scope <resourceId> --include-inherited -o table

# role name ↔ GUID, and what a role allows
az role definition list --name "Search Index Data Reader" --query "[].{name:roleName, id:name}" -o table
az role definition list --name "Foundry User" --query "[].permissions[].dataActions" -o json

# remove
az role assignment delete --assignee <objectId> --role "Search Index Data Reader" --scope <resourceId>
```

## 8. Custom role (least privilege)

```bash
cat > role-agent-reader.json <<'EOF'
{
  "Name": "Agentlab Search Query Only",
  "Description": "Query indexes, nothing else.",
  "Actions": [],
  "DataActions": [ "Microsoft.Search/searchServices/indexes/documents/read" ],
  "AssignableScopes": [ "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-agentlab-dev" ]
}
EOF
az role definition create --role-definition @role-agent-reader.json
```

## Exam notes

- **Actions vs DataActions**: control plane (create/delete the resource) vs data plane (read documents, call a model).
  "Contributor" has no data actions → it can create an index service but can't read documents with a token.
- Give roles to **groups**, and to **managed identities** for services. Keys only as a last resort, kept in Key Vault.
- **Zero Trust for agents**: one identity per agent (Entra Agent ID / separate managed identities), the smallest scope,
  no shared admin keys → a hacked agent can't move sideways (lateral movement).
- **Privileged Identity Management (PIM)**: make Owner / admin roles *eligible* (just-in-time), not permanent.
- Conditional Access and sign-in logs live in Entra ID, not in the resource group.
