"""Locust test for Azure Load Testing.

Runs locally too:  pip install locust && locust -f locustfile.py --host https://app-agentlab-dev-01.azurewebsites.net
In Azure Load Testing the host, users and run time come from LOCUST_* env vars (see commands/06-load-testing.md).
"""
import os

from locust import HttpUser, between, task

SEARCH_URL = os.environ.get("SEARCH_URL", "")          # https://srch-...search.windows.net/indexes/doc-chunks-v1/docs/search?api-version=2026-10-01
SEARCH_KEY = os.environ.get("SEARCH_QUERY_KEY", "")    # pass as a Key Vault secret, never in plain env


class AppUser(HttpUser):
    wait_time = between(1, 3)

    @task(5)
    def health(self):
        self.client.get("/api/health", name="health")

    @task(1)
    def search(self):
        # Read-only query key. Skipped if not configured.
        if not (SEARCH_URL and SEARCH_KEY):
            return
        self.client.post(
            SEARCH_URL,
            name="search",
            headers={"api-key": SEARCH_KEY, "Content-Type": "application/json"},
            json={"search": "vacation days", "queryType": "semantic",
                  "semanticConfiguration": "default-semantic-config", "top": 3},
        )
