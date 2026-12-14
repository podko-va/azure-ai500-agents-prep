# 08 — Infrastructure as code: delete everything, deploy it back the same

Goal: the lab should be **portable** (any subscription, any region, any person can run it) and the **settings
should be saved**, so I can delete the whole resource group at night and bring back the same setup in the morning.

## Three layers — each one is saved differently

| Layer | Examples | Saved as | Tool |
|---|---|---|---|
| **Control plane** (Azure resources) | resource group, Foundry, deployments, AI Search service, Key Vault, roles, load test resource | `infra/terraform/*.tf` or `infra/bicep/main.bicep` (= ARM) | `terraform apply` / `az deployment group create` |
| **Data plane settings** (inside services) | index schema, vectorizer, semantic config, knowledge sources, knowledge bases, agent definitions, project connections | JSON templates in `search/`, `agent/` + `scripts/apply-data-plane.sh` | REST (`curl`, `az rest`) |
| **Data** | PDFs, chunks, vectors, chat history | blob storage / your source folder; Mongo dump | re-index; `scripts/backup.sh` |
| Secrets | keys, connection strings | **not in git** | Key Vault, managed identities (fewer secrets to save) |

Why the split: ARM, Bicep and Terraform create the **search service** but not the **index**, the **knowledge base** or
the **agent** — those live behind the service's own REST API. And **vectors can't be exported**
(`retrievable: false`); you rebuild them by re-embedding the same text with the same model.

## Folder map

```text
infra/terraform/   versions.tf  variables.tf  main.tf  outputs.tf  terraform.tfvars.example   (validated with terraform validate)
infra/bicep/       main.bicep  main.bicepparam                                               (not compiled yet — run az bicep build)
search/  agent/    data-plane templates with __PLACEHOLDERS__
scripts/apply-data-plane.sh    templates → live services
scripts/export-data-plane.sh   live services → state/<env>/*.json  (to see drift; private!)
scripts/backup.sh              full read-only backup before delete
```

## Option A — Terraform

Template:
```bash
cd infra/terraform
cp terraform.tfvars.example terraform.tfvars        # location, prefix, env, developer group
az login && export ARM_SUBSCRIPTION_ID="$SUB"
terraform init
terraform plan -out tfplan
terraform apply tfplan
terraform output
```
Example:
```bash
cd infra/terraform
export ARM_SUBSCRIPTION_ID=00000000-0000-0000-0000-000000000000
terraform init
terraform plan -var location=eastus2 -var prefix=agentlab -var env=dev -out tfplan
terraform apply tfplan
```
- Foundry **project** uses the `azapi` provider (`Microsoft.CognitiveServices/accounts/projects@2025-06-01`), the rest is `azurerm`.
- Roles from [commands/00 §6](00-entra-id-and-roles.md#6-all-role-assignments-in-this-lab) are in `main.tf`
  (`azurerm_role_assignment.service` / `.human`). The runner needs Owner or RBAC Administrator.
- `purge_soft_delete_on_destroy = true` for Cognitive Services → `terraform destroy` frees the Foundry name at once.
  Key Vault is **not** purged (safety net).
- Keep state remote (the commented `backend "azurerm"` block). Local `terraform.tfstate` is git-ignored — it can hold secrets.

Another environment = another tfvars / workspace:
```bash
terraform workspace new test
terraform apply -var env=test
```

## Option B — Bicep (ARM)

Template:
```bash
az group create -n "$RG" -l "$LOCATION"
az deployment group what-if -g "$RG" -f infra/bicep/main.bicep -p infra/bicep/main.bicepparam
az deployment group create  -g "$RG" -f infra/bicep/main.bicep -p infra/bicep/main.bicepparam
```
Example:
```bash
az group create -n rg-agentlab-dev -l eastus2
az deployment group create -g rg-agentlab-dev -f infra/bicep/main.bicep \
  -p infra/bicep/main.bicepparam -p humanPrincipalId=$(az ad signed-in-user show --query id -o tsv)
```
See the plain ARM JSON: `az bicep build -f infra/bicep/main.bicep` → `main.json`.
Role assignment names use `guid(scope, principal, role)`, so re-deploying does not create duplicates.

## Get templates from what already exists

```bash
# ARM JSON of a whole resource group (good start, needs cleanup: hard-coded IDs, extra defaults)
az group export -n rg-agentlab-dev --skip-all-params > arm-export.json
# ARM → Bicep
az bicep decompile --file arm-export.json
# existing resources → Terraform code + state
aztfexport resource-group rg-agentlab-dev
```

## Then the data plane

```bash
source config.env
bash scripts/apply-data-plane.sh                  # index + KS + KB (minimal) + project connection + agent
KB_MODE=low bash scripts/apply-data-plane.sh      # same, KB with model planning
```
Then load documents (commands/03 §4 or an indexer). Check with [commands/07](07-verify-and-delete.md).

## The nightly loop (cheap lab)

```bash
# evening
source config.env
bash scripts/export-data-plane.sh && git diff --stat state/   # did I change something in the portal? copy it into the templates
bash scripts/backup.sh                                         # optional full backup
terraform -chdir=infra/terraform destroy                       # or: az group delete -n "$RG" --yes

# morning
terraform -chdir=infra/terraform apply
bash scripts/apply-data-plane.sh
# re-load docs → test → work
```

## Rules I follow

- **Nothing only in the portal.** If I click something, I put it into a template the same day (`export-data-plane.sh` + `git diff` shows what).
- **Names from variables**, never hard-coded IDs → the same code works in dev / test / prod and in another subscription.
- **Identities, not keys** → fewer secrets to save and rotate; a fresh deploy just works.
- **PUT, not POST**, for anything that should be idempotent; re-running must be safe.
- **Pin versions**: provider versions, API versions, model versions.
- `state/` (live export) has real names and IDs → keep it in a **private** repo; it is git-ignored here.

## Exam notes

- "Infrastructure-as-code deployments and testing" and "multi-environment release strategies, rollback" are in domain 4.
- `what-if` (Bicep) and `terraform plan` are the review step in CI/CD before apply.
- Blue/green with IaC: deploy a second environment from the same code, switch traffic (APIM / Front Door), keep the old one for rollback.
- Drift = the live setup no longer matches the code. Find it with `terraform plan`, `what-if`, and an export + diff for data-plane settings.
