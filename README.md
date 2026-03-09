# Load Testing Tool Meta-Benchmark

Comparative evaluation of **k6**, **Locust**, and **Gatling** for simulating massive ingestion of press articles into an on-premise object-storage data lake.

## Workspace Layout

```
load_benchmark/
├── dummy-target/                        # Lightweight Node.js ingest API
│   ├── server.js
│   └── mock_article.json                # ~45 KB realistic press article
├── k6-benchmark/
│   └── script.js
├── locust-benchmark/
│   └── locustfile.py
├── gatling-benchmark/
│   ├── package.json                     # @gatling.io JS SDK
│   ├── resources/mock_article.json      # Payload copy for Gatling
│   └── src/ingestSimulation.gatling.js
├── jmeter-benchmark/
│   └── ingest-test.jmx                  # JMeter test plan
├── run_all.sh                           # One-shot orchestration script
└── README.md
```

---

## 1. Install Prerequisites

### macOS (Homebrew)

```bash
# Node.js (required — powers the dummy target + Gatling JS SDK)
brew install node

# k6
brew install k6

# Python + Locust
brew install python
pip install locust

# JMeter
brew install jmeter
```

### Verify

```bash
node -v    # ≥ 20.x
k6 version
locust -V
jmeter -v
```

---

## 2. Install Project Dependencies

```bash
# From the project root:
cd gatling-benchmark && npm install && cd ..
```

That's the only install step — k6, Locust, and JMeter need no per-project setup, and the dummy target uses zero npm dependencies.

---

## 3. Run Everything (One Command)

The easiest way to fire off all three benchmarks sequentially:

```bash
./run_all.sh
```

This will:

1. Start the dummy target API on `localhost:3000`
2. Run **k6** → **Locust** → **Gatling** one after another
3. Print each tool's results to stdout
4. Auto-kill the dummy target when done

### Customize

```bash
# Change the number of virtual users and test duration:
VUS=500 DURATION=120s ./run_all.sh
```

---

## 4. Run Individually

If you prefer to run benchmarks one at a time:

### Start the Dummy Target (Terminal 1)

```bash
cd dummy-target
node server.js
# → [primary] Spawning N workers on port 3000…
```

Verify:

```bash
curl -s -X POST http://localhost:3000/ingest \
  -H "Content-Type: application/json" \
  -d '{"test": true}'
# → {"status":"ok"}
```

### k6 (Terminal 2)

```bash
cd k6-benchmark
k6 run script.js

# Override concurrency:
k6 run --vus 500 --duration 120s script.js
```

### Locust (Terminal 2)

```bash
cd locust-benchmark

# Headless (CLI output):
locust -f locustfile.py \
  --host http://localhost:3000 \
  --headless \
  -u 200 -r 200 -t 60s

# With web UI at http://localhost:8089:
locust -f locustfile.py --host http://localhost:3000
```

### Gatling (Terminal 2)

```bash
cd gatling-benchmark
npx gatling run --simulation ingestSimulation
# HTML report → target/gatling/*/index.html
```

### JMeter (Terminal 2)

```bash
cd jmeter-benchmark

# CLI mode (headless): 200 threads, 60s
jmeter -n -t ingest-test.jmx -l results.jtl -e -o report/
# HTML report → report/index.html

# Override users/duration:
jmeter -n -t ingest-test.jmx -Jusers=500 -Jduration=120 -l results.jtl -e -o report/
```

---

## 5. Collect Resource Usage

While a benchmark is running, open another terminal:

```bash
# Quick snapshot
ps aux | grep -E "k6|locust|gatling|jmeter" | grep -v grep

# Live monitoring
top -l 0 -pid $(pgrep -f "k6|locust|gatling") -s 2
```

---

## Tips

- Run each benchmark **one at a time** to avoid contention.
- Restart the dummy target between runs for a clean baseline.
- Use the **same machine** with other apps closed for fair comparison.
- Let each run reach steady state (~10 s) before recording peak metrics.
- Gatling generates a full HTML report with percentile charts automatically.
