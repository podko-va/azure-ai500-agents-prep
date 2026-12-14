# 06 — Azure Load Testing (URL test and Locust), low cost

Azure Load Testing (now under **Azure App Testing**) runs **JMeter**, **Locust** or simple **URL** tests from Azure.
Files: [`loadtest/`](../loadtest/).

| File | What |
|---|---|
| `requests.json` | URL test: GET `/api/health`, 10 users, 5 min, 30 s ramp-up |
| `url-test.yaml` | test config for the URL test (1 engine, fail criteria, auto-stop) |
| `locustfile.py` | Locust test: health (5×) + a search query (1×) |
| `locust-test.yaml` | test config for the Locust test |

What to point it at: your App Service (`commands/extra/rag-baseline-openai-appservice.md` §8) or any HTTPS endpoint.
**Do not** load-test the agent or model endpoints by default — every call costs tokens and eats TPM quota (429s).
If you must, test with a tiny prompt, few users, and watch the deployment's quota.

The `az load` extension installs by itself on first use (needs Azure CLI 2.66+).

## 1. Load testing resource

Template:
```bash
az load create -n "$LOADTEST" -g "$RG" -l "$LOCATION"
```
Example:
```bash
az load create -n lt-agentlab-dev -g rg-agentlab-dev -l eastus2
```

## 2a. URL test (no script)

Template:
```bash
az load test create --load-test-resource "$LOADTEST" -g "$RG" --test-id "$TEST_ID" \
  --display-name "Smoke test - health" \
  --test-plan loadtest/requests.json --test-type URL --engine-instances 1
# or everything from the YAML:
az load test create --load-test-resource "$LOADTEST" -g "$RG" --test-id "$TEST_ID" \
  --load-test-config-file loadtest/url-test.yaml
```
Example:
```bash
az load test create --load-test-resource lt-agentlab-dev -g rg-agentlab-dev --test-id smoke-health \
  --display-name "Smoke test - health" \
  --test-plan loadtest/requests.json --test-type URL --engine-instances 1
```

## 2b. Locust test

Template:
```bash
az load test create --load-test-resource "$LOADTEST" -g "$RG" --test-id locust-app-search \
  --display-name "Locust - app health + search" \
  --test-plan loadtest/locustfile.py --test-type Locust --engine-instances 1 \
  --env LOCUST_HOST="https://$APP.azurewebsites.net" LOCUST_USERS=10 LOCUST_SPAWN_RATE=2 LOCUST_RUN_TIME=300 \
  --secret SEARCH_QUERY_KEY="https://$KV.vault.azure.net/secrets/search-query-key"
```
Example:
```bash
az load test create --load-test-resource lt-agentlab-dev -g rg-agentlab-dev --test-id locust-app-search \
  --display-name "Locust - app health + search" \
  --test-plan loadtest/locustfile.py --test-type Locust --engine-instances 1 \
  --env LOCUST_HOST=https://app-agentlab-dev-01.azurewebsites.net LOCUST_USERS=10 LOCUST_SPAWN_RATE=2 LOCUST_RUN_TIME=300 \
  --secret SEARCH_QUERY_KEY=https://kv-agentlab-dev-01.vault.azure.net/secrets/search-query-key
```
- The load testing resource needs an identity with **Key Vault Secrets User** to read the secret
  (`az load update -n lt-agentlab-dev -g rg-agentlab-dev --identity-type SystemAssigned`, then a role assignment).
- ⚠ I did not test that a Key Vault secret reaches Locust as an environment variable. If `SEARCH_QUERY_KEY` is empty,
  the search task just skips. Check the run log.
- Try the Locust file locally first, it costs nothing:
  `pip install locust && locust -f loadtest/locustfile.py --host https://app-agentlab-dev-01.azurewebsites.net --headless -u 5 -r 1 -t 60s`

## 3. Run it

Template:
```bash
RUN_ID="run-$(date +%Y%m%d-%H%M%S)"
az load test-run create --load-test-resource "$LOADTEST" -g "$RG" --test-id "$TEST_ID" --test-run-id "$RUN_ID"
```
Example:
```bash
az load test-run create --load-test-resource lt-agentlab-dev -g rg-agentlab-dev --test-id smoke-health --test-run-id run-20261214-101500
```
It waits until the run ends (`--no-wait` to return at once). Stop early: `az load test-run stop ...`.

## 4. Results

Template:
```bash
az load test-run show --load-test-resource "$LOADTEST" -g "$RG" --test-run-id "$RUN_ID" \
  --query "{status:status, result:testResult, vu:virtualUsers, start:startDateTime, end:endDateTime}" -o table

az load test-run metrics list --load-test-resource "$LOADTEST" -g "$RG" --test-run-id "$RUN_ID" \
  --metric-namespace LoadTestRunMetrics --metric-name ResponseTime --aggregation Average --interval PT1M -o table

az load test-run download-files --load-test-resource "$LOADTEST" -g "$RG" --test-run-id "$RUN_ID" \
  --path ./loadtest-results --report --result --log --force
```
Example:
```bash
az load test-run show --load-test-resource lt-agentlab-dev -g rg-agentlab-dev --test-run-id run-20261214-101500 -o table
az load test-run download-files --load-test-resource lt-agentlab-dev -g rg-agentlab-dev --test-run-id run-20261214-101500 \
  --path ./loadtest-results --report --result --log --force
```
`loadtest-results/` is in `.gitignore`. Open the HTML report from the zip.

Compare with an earlier run (preview): `az load test set-baseline ...` then `az load test compare-to-baseline ...`.

## 5. Delete

```bash
az load delete -n lt-agentlab-dev -g rg-agentlab-dev --yes
```

## Keep it cheap

- Billing is per **virtual user hour (VUH)** = users × minutes ÷ 60.
- Since March 1, 2026 each run is charged at least **10 virtual users per engine** and at least **10 minutes**.
  So a 1-minute test with 2 users still costs like 10 users × 10 min. Make each run count.
- 1 engine, 10 users, 5–10 minutes is enough for a smoke test. Raise users only after it passes.
- Use `autoStop` and `failureCriteria` in the YAML so a broken app does not burn the full run.
- Run Locust **locally** while you write the script; use Azure only for the real run.
- I could not read the per-VUH price (the pricing page did not render it). Check the
  [pricing page](https://azure.microsoft.com/en-us/pricing/details/load-testing/) or the Azure pricing calculator before big runs.

## Exam notes

- Load tests belong in **CI/CD** (GitHub Actions `azure/load-testing@v1`) with `failureCriteria` as a release gate.
- For agents, load = TPM/RPM limits. Plan for 429s: retries with backoff, smaller models for simple steps,
  caching (prompt / semantic / response), batching, and limits on how many sub-agents run at once.
