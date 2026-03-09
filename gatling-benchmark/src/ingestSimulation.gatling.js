import {
  simulation,
  scenario,
  constantConcurrentUsers,
  global,
  RawFileBody,
  forever,
} from "@gatling.io/core";
import { http, status } from "@gatling.io/http";

/**
 * Gatling JS simulation — sends the mock press article payload
 * to POST /ingest at maximum concurrency.
 *
 * Uses a closed injection model with forever() to keep 200 users
 * looping continuously for 60s — matching k6 and Locust behavior.
 *
 * Run with:
 *   npx gatling run --simulation ingestSimulation
 */
export default simulation((setUp) => {
  // HTTP protocol configuration
  const httpProtocol = http
    .baseUrl("http://localhost:3000")
    .acceptHeader("application/json")
    .contentTypeHeader("application/json");

  // Scenario: POST mock article in an infinite loop
  const ingestScenario = scenario("Ingest Articles").forever().on(
    http("POST /ingest")
      .post("/ingest")
      .body(RawFileBody("mock_article.json"))
      .check(status().is(200))
  );

  // Closed injection: keep exactly 200 concurrent users for 60 seconds
  setUp(
    ingestScenario.injectClosed(
      constantConcurrentUsers(200).during(60)
    )
  )
    .maxDuration(60)
    .assertions(global().failedRequests().count().lt(1.0))
    .protocols(httpProtocol);
});
