"""
Locust load test — FastHttpUser for maximum throughput.
Reads mock_article.json once and POSTs it to /ingest as fast as possible.
"""

import json
import os
from locust import task, events
from locust.contrib.fasthttp import FastHttpUser

# ─── Load the mock article payload once at module level ──────────────────────
_PAYLOAD_PATH = os.path.join(
    os.path.dirname(__file__), "..", "dummy-target", "mock_article.json"
)

with open(_PAYLOAD_PATH, "r", encoding="utf-8") as f:
    _ARTICLE_BYTES = f.read().encode("utf-8")

_HEADERS = {"Content-Type": "application/json"}


class IngestUser(FastHttpUser):
    """
    Simulates a client that ingests press articles as fast as possible.

    Run with:
        locust -f locustfile.py --host http://localhost:3000 \
               --headless -u 200 -r 200 -t 60s
    """

    # No wait between tasks — full blast.
    wait_time = lambda self: 0

    @task
    def post_article(self):
        self.client.post("/ingest", data=_ARTICLE_BYTES, headers=_HEADERS)
