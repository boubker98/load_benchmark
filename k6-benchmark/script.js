import http from "k6/http";
import { check, sleep } from "k6";
import { SharedArray } from "k6/data";

// ─── Load the mock article once at init time (shared across VUs) ────────────
const payload = open("../dummy-target/mock_article.json");

// ─── Scenario configuration ─────────────────────────────────────────────────
// Adjust `vus` and `duration` to taste. These defaults push hard.
export const options = {
  scenarios: {
    max_throughput: {
      executor: "constant-vus",
      vus: 200,
      duration: "60s",
    },
  },
  thresholds: {
    http_req_failed: ["rate<0.01"],   // <1% errors
    http_req_duration: ["p(95)<500"], // 95th percentile under 500ms
  },
};

// ─── Headers ────────────────────────────────────────────────────────────────
const headers = { "Content-Type": "application/json" };

// ─── Main VU function ───────────────────────────────────────────────────────
export default function () {
  const res = http.post("http://localhost:3000/ingest", payload, { headers });

  check(res, {
    "status is 200": (r) => r.status === 200,
  });
}
