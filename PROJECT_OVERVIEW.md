# Project Overview — Load Testing Tool Meta-Benchmark

## Context

We are building a **data lake** on **on-premise object storage** that will ingest a high volume of press and media articles. Each article is a JSON payload (~45 KB) containing the full article body, metadata, author information, media references, and ingestion tracking fields.

The critical path in this architecture is the **ingestion endpoint** — the API that receives articles from upstream feeds and writes them into the data lake. Before going to production, we need to know exactly how this endpoint behaves under extreme load: how many articles per second it can absorb, where it breaks, and what resources it consumes.

## Objective

This project is **not** a load test of a real system. It is a **meta-benchmark** — a structured comparison of **three load testing tools** to determine which one we should adopt as our standard for all future performance testing.

The three tools under evaluation are:

| Tool | Language | Runtime |
|------|----------|---------|
| **k6** | JavaScript | Go binary (compiled) |
| **Locust** | Python | Python process |
| **Gatling** | JavaScript (JS SDK) | JVM (bundled) |
| **JMeter** | XML test plan (.jmx) | JVM |

## What We Are Measuring

We are measuring the **tools themselves**, not the target system. The dummy target is intentionally a no-op (returns `200 OK` immediately, zero I/O) so that it never becomes the bottleneck. This isolates the performance characteristics of each load testing tool.

For each tool, we record:

- **Max RPS** — Peak requests per second the tool can generate on this hardware.
- **CPU usage** — How much CPU the tool consumes while generating load.
- **RAM usage** — Memory footprint at peak throughput.
- **Lines of code** — Complexity of the test script (a proxy for developer experience).
- **Setup effort** — Dependencies, installation steps, and time-to-first-test.

## How It Works

```
┌─────────────────┐         POST /ingest          ┌─────────────────┐
│                 │  ───────── (×45KB JSON) ──────▸│                 │
│   Load Tool     │                                │  Dummy Target   │
│  (k6 / Locust   │  ◂──────── 200 OK ────────────│  (Node.js)      │
│   / Gatling)    │                                │                 │
└─────────────────┘                                └─────────────────┘
        │                                                  │
        ▼                                                  ▼
  Tool metrics:                                     Does nothing.
  RPS, latency,                                     Returns 200 OK
  errors                                            as fast as possible.
```

Each tool reads the same `mock_article.json` payload and sends it as a `POST` request to `http://localhost:3000/ingest` at maximum concurrency for 60 seconds. The dummy target is a clustered Node.js HTTP server (one worker per CPU core) that drains the request body and responds immediately — no disk writes, no database, no processing.

## Expected Outcome

After running all three benchmarks on the same machine under identical conditions, we will have empirical data to fill in the **decision matrix** and make a justified recommendation on which tool to standardize for our performance testing practice.

The final deliverable is a completed benchmark report comparing the three tools across all metrics, with a clear recommendation and rationale.
