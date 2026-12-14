# 00b — How to choose a region

Pick the region **before** you create anything: most resources can't move, and Foundry projects,
search services and model deployments are tied to their region.

## Checklist (in this order)

1. **Rules first — data residency.** If data must stay in the EU / a country, pick a region there,
   and use **Standard** or **DataZone** model deployments, not **GlobalStandard** (Global may process anywhere).
2. **The models you need exist there** (gpt-5-mini, text-embedding-3-small) with the deployment type you want.
3. **Quota left** for those models in that region (TPM).
4. **Services exist there**: Foundry Agent Service, AI Search with **semantic ranker** (needed for knowledge bases),
   Azure Load Testing, Cosmos DB vCore if you use it.
5. **Everything in one region** — less latency, no cross-region data transfer, simpler network rules.
6. **Close to users** for the app; for a pure lab, a big US region (eastus2, swedencentral for EU) usually has the most models.
7. **Paired region** for disaster recovery in prod (e.g. eastus2 ↔ centralus).
8. **Price** — some services cost a bit more in some regions; check the pricing calculator.

## Commands

All region names:
```bash
az account list-locations --query "[?metadata.regionType=='Physical'].{name:name, geo:metadata.geographyGroup, pair:metadata.pairedRegion[0].name}" -o table
```

Which models (and versions, deployment types) a region has:

Template:
```bash
az cognitiveservices model list -l "$LOCATION" \
  --query "[?model.name=='$CHAT_MODEL' || model.name=='$EMBED_MODEL'].{model:model.name, version:model.version, skus:join(',', model.skus[].name)}" -o table
```
Example:
```bash
az cognitiveservices model list -l eastus2 \
  --query "[?model.name=='gpt-5-mini' || model.name=='text-embedding-3-small'].{model:model.name, version:model.version, skus:join(',', model.skus[].name)}" -o table
```

Compare a few regions in one go:
```bash
for r in eastus2 swedencentral westus3 francecentral; do
  echo "== $r"; az cognitiveservices model list -l $r --query "[?model.name=='gpt-5-mini'].model.skus[].name" -o tsv | sort -u | tr '\n' ' '; echo
done
```

Quota (used / limit) per model and deployment type:

Template:
```bash
az cognitiveservices usage list -l "$LOCATION" --query "[?contains(name.value,'gpt-5-mini') || contains(name.value,'embedding')].{name:name.value, used:currentValue, limit:limit}" -o table
```
Example:
```bash
az cognitiveservices usage list -l eastus2 --query "[?contains(name.value,'gpt-5-mini')].{name:name.value, used:currentValue, limit:limit}" -o table
```

Is a service type available in a region?
```bash
az provider show -n Microsoft.Search          --query "resourceTypes[?resourceType=='searchServices'].locations" -o tsv
az provider show -n Microsoft.LoadTestService --query "resourceTypes[?resourceType=='loadTests'].locations" -o tsv
az provider show -n Microsoft.CognitiveServices --query "resourceTypes[?resourceType=='accounts'].locations" -o tsv
```

Things the CLI can't tell you well — check the docs tables:
- Foundry Agent Service regions and which tools work where:
  https://learn.microsoft.com/en-us/azure/foundry/agents/concepts/model-region-support
- Model availability tables (by deployment type):
  https://learn.microsoft.com/en-us/azure/foundry/foundry-models/concepts/models-sold-directly-by-azure
- AI Search: semantic ranker and agentic retrieval regions:
  https://learn.microsoft.com/en-us/azure/search/search-region-support

(If a link moved, search the page title on Microsoft Learn — these docs move often.)

## If the model is not in your region

- Put the **Foundry resource** in a region that has the model, keep the rest where it is. Search can call a Foundry
  resource in another region (vectorizer and knowledge base use the resource URL). You pay latency and maybe data transfer.
- Or use **GlobalStandard** deployment (if residency rules allow).

## Lab default

`eastus2` — wide model list, Foundry Agent Service, AI Search semantic ranker, Load Testing.
EU option: `swedencentral`. Check the commands above on the day you build; availability changes.

## Exam notes

- Residency question → Standard / DataZone deployment in the right geography; GlobalStandard is the "cheapest, most quota" answer only when residency doesn't matter.
- Availability question → multiple regions + a gateway (API Management) with load balancing / failover across Foundry resources.
- 429 / quota question → more quota, more regions behind APIM, PTU (provisioned) for steady high load.
