#!/usr/bin/env bash
#
# run_all.sh — Start the dummy target, then run k6, Locust, Gatling, and JMeter
#              benchmarks sequentially. All outputs are saved to results/.
#
# Usage:
#   chmod +x run_all.sh
#   ./run_all.sh
#
# Override defaults:
#   VUS=500 DURATION=120s ./run_all.sh
#
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
RESULTS_DIR="$ROOT_DIR/results"
DURATION="${DURATION:-60s}"
VUS="${VUS:-200}"
DURATION_SECS=$(echo "$DURATION" | sed 's/s$//')

# ─── Colors ──────────────────────────────────────────────────────────────────
GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

banner() { echo -e "\n${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"; echo -e "${GREEN}  $1${NC}"; echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}\n"; }

# ─── Create results directory ────────────────────────────────────────────────
mkdir -p "$RESULTS_DIR"
echo -e "${GREEN}Results will be saved to: ${RESULTS_DIR}${NC}"

# ─── 1. Start the dummy target ──────────────────────────────────────────────
banner "Starting dummy target on :3000"
node "$ROOT_DIR/dummy-target/server.js" &
TARGET_PID=$!
sleep 2

# Verify it's alive
if ! curl -sf -o /dev/null -X POST http://localhost:3000/ingest \
  -H "Content-Type: application/json" -d '{"healthcheck":true}'; then
  echo "ERROR: Dummy target failed to start."
  kill $TARGET_PID 2>/dev/null
  exit 1
fi
echo -e "${GREEN}✓ Dummy target running (PID $TARGET_PID)${NC}"

# Cleanup on exit
cleanup() {
  echo -e "\n${YELLOW}Shutting down dummy target (PID $TARGET_PID)…${NC}"
  kill $TARGET_PID 2>/dev/null
  wait $TARGET_PID 2>/dev/null
}
trap cleanup EXIT

# ─── 2. k6 ──────────────────────────────────────────────────────────────────
if command -v k6 &>/dev/null; then
  banner "Running k6 benchmark (${VUS} VUs × ${DURATION})"
  k6 run --vus "$VUS" --duration "$DURATION" \
    --summary-export "$RESULTS_DIR/k6-summary.json" \
    "$ROOT_DIR/k6-benchmark/script.js" 2>&1 | tee "$RESULTS_DIR/k6-output.txt" || true
  echo ""
else
  echo -e "${YELLOW}⚠ k6 not found — skipping. Install with: brew install k6${NC}"
fi

# ─── 3. Locust ──────────────────────────────────────────────────────────────
if command -v locust &>/dev/null; then
  banner "Running Locust benchmark (${VUS} users × ${DURATION})"
  locust -f "$ROOT_DIR/locust-benchmark/locustfile.py" \
    --host http://localhost:3000 \
    --headless \
    -u "$VUS" -r "$VUS" -t "$DURATION" \
    --csv "$RESULTS_DIR/locust" \
    --json 2>&1 | tee "$RESULTS_DIR/locust-output.txt" || true
  echo ""
else
  echo -e "${YELLOW}⚠ locust not found — skipping. Install with: pip install locust${NC}"
fi

# ─── 4. Gatling ─────────────────────────────────────────────────────────────
if command -v npx &>/dev/null && [ -d "$ROOT_DIR/gatling-benchmark/node_modules" ]; then
  banner "Running Gatling JS benchmark"
  (cd "$ROOT_DIR/gatling-benchmark" && npx gatling run --simulation ingestSimulation) 2>&1 | tee "$RESULTS_DIR/gatling-output.txt" || true
  # Copy the latest Gatling HTML report
  LATEST_GATLING=$(ls -td "$ROOT_DIR/gatling-benchmark/target/gatling/"*/ 2>/dev/null | head -1)
  if [ -n "$LATEST_GATLING" ]; then
    cp -r "$LATEST_GATLING" "$RESULTS_DIR/gatling-report/" 2>/dev/null || true
  fi
  echo ""
else
  echo -e "${YELLOW}⚠ Gatling JS not ready — run 'cd gatling-benchmark && npm install' first${NC}"
fi

# ─── 5. JMeter ──────────────────────────────────────────────────────────────
if command -v jmeter &>/dev/null; then
  banner "Running JMeter benchmark (${VUS} threads × ${DURATION})"
  rm -rf "$ROOT_DIR/jmeter-benchmark/report" "$ROOT_DIR/jmeter-benchmark/results.jtl"
  jmeter -n -t "$ROOT_DIR/jmeter-benchmark/ingest-test.jmx" \
    -Jusers="$VUS" -Jduration="$DURATION_SECS" \
    -l "$RESULTS_DIR/jmeter-results.jtl" \
    -e -o "$RESULTS_DIR/jmeter-report/" 2>&1 | tee "$RESULTS_DIR/jmeter-output.txt" || true
  echo ""
else
  echo -e "${YELLOW}⚠ jmeter not found — skipping. Install with: brew install jmeter${NC}"
fi

# ─── Summary ────────────────────────────────────────────────────────────────
banner "All benchmarks complete!"
echo -e "${GREEN}All outputs saved to:${NC} $RESULTS_DIR"
echo ""
echo "  results/"
[ -f "$RESULTS_DIR/k6-summary.json" ]      && echo "  ├── k6-summary.json        ← structured metrics (JSON)"
[ -f "$RESULTS_DIR/k6-output.txt" ]         && echo "  ├── k6-output.txt           ← full console output"
[ -f "$RESULTS_DIR/locust-output.txt" ]     && echo "  ├── locust-output.txt       ← full console output + JSON stats"
[ -f "$RESULTS_DIR/locust_stats.csv" ]      && echo "  ├── locust_stats.csv        ← request statistics"
[ -f "$RESULTS_DIR/locust_stats_history.csv" ] && echo "  ├── locust_stats_history.csv"
[ -f "$RESULTS_DIR/locust_failures.csv" ]   && echo "  ├── locust_failures.csv"
[ -d "$RESULTS_DIR/gatling-report" ]        && echo "  ├── gatling-report/         ← HTML report (open index.html)"
[ -f "$RESULTS_DIR/gatling-output.txt" ]    && echo "  ├── gatling-output.txt      ← full console output"
[ -f "$RESULTS_DIR/jmeter-results.jtl" ]    && echo "  ├── jmeter-results.jtl      ← raw sample data"
[ -d "$RESULTS_DIR/jmeter-report" ]         && echo "  ├── jmeter-report/          ← HTML report (open index.html)"
[ -f "$RESULTS_DIR/jmeter-output.txt" ]     && echo "  └── jmeter-output.txt       ← full console output"
echo ""
