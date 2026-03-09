/**
 * Dummy Ingest Target — Zero-dependency, clustered Node.js HTTP server.
 * Accepts POST /ingest and immediately returns 200 OK.
 * Forks one worker per CPU core for maximum throughput.
 */

const http = require("node:http");
const cluster = require("node:cluster");
const os = require("node:os");

const PORT = process.env.PORT || 3000;
const OK_BODY = '{"status":"ok"}';

if (cluster.isPrimary) {
  const numCPUs = os.cpus().length;
  console.log(`[primary] Spawning ${numCPUs} workers on port ${PORT}…`);

  for (let i = 0; i < numCPUs; i++) {
    cluster.fork();
  }

  cluster.on("exit", (worker, code) => {
    console.log(`[primary] Worker ${worker.process.pid} exited (code ${code}). Restarting…`);
    cluster.fork();
  });
} else {
  const server = http.createServer((req, res) => {
    if (req.method === "POST" && req.url === "/ingest") {
      // Drain the incoming body as fast as possible without buffering it.
      req.on("data", () => {});
      req.on("end", () => {
        res.writeHead(200, {
          "Content-Type": "application/json",
          "Content-Length": OK_BODY.length,
        });
        res.end(OK_BODY);
      });
      return;
    }

    res.writeHead(404, { "Content-Type": "application/json" });
    res.end('{"error":"not found"}');
  });

  server.listen(PORT, () => {
    console.log(`[worker ${process.pid}] Listening on :${PORT}`);
  });
}
