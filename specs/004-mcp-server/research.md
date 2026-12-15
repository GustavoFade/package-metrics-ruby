# Research — MCP Server for Agent Access

**Feature**: `004-mcp-server` | **Date**: 2026-12-15

No `NEEDS CLARIFICATION` remains. Each decision records the choice, the
rationale, and the alternatives rejected.

## R1. Protocol implementation: official `mcp` gem

- **Decision**: Use the official Ruby SDK, `mcp ~> 1.13` (1.13.1 at planning
  time, Apache-2.0, required Ruby `>= 2.7`, runtime dependency
  `json_schemer >= 2.4`). Define tools with `MCP::Server#define_tool` and return
  `MCP::Tool::Response` objects with text content, `structured_content:`, and
  `error:`.
- **Rationale**: The SDK implements JSON-RPC 2.0 framing, lifecycle negotiation,
  tool discovery, JSON Schema argument validation (`json_schemer`), structured
  content, error results, and both transports. Those are protocol concerns, not
  product value. The gem's Ruby floor and license fit the project.
- **Alternatives considered**: hand-rolled JSON-RPC/Streamable HTTP/stdio
  framing (large, security-sensitive, and untestable against real clients);
  other community gems (less complete); no SDK and a custom REST API (not MCP).
- **Consequence**: `mcp` is a runtime dependency. `lib/package_metrics/mcp.rb`
  is required lazily by `CLI` only for the `mcp` subcommand, so ordinary
  `analyze` runs do not load the SDK, Rack, or Puma.

## R2. Transport configuration

- **Decision**:
  - **stdio**: `MCP::Server::Transports::StdioTransport.new(server).open`. The
    SDK owns `$stdin`/`$stdout`, reads newline-delimited frames, answers protocol
    messages on stdout, and returns normally on EOF. Its `Interrupt` path exits
    130; EOF is the clean-shutdown path required by the spec.
  - **HTTP**: `MCP::Server::Transports::StreamableHTTPTransport` with
    `stateless: true`, `enable_json_response: true`, and
    `serve_subscriptions_listen: false`. Keep DNS-rebinding protection at its
    default (`true`) and rely on its loopback `Host` defaults
    (`127.0.0.1`, `::1`, `localhost`); an absent `Origin` is unaffected and a
    browser `Origin` must be same-origin or allow-listed.
- **Rationale**: Stateless mode removes session state and expiry, which matches
  "no cache" and independent requests; JSON responses avoid SSE buffering and
  simplify tests; disabling subscription streams removes unrelated surface
  (the product sends no server-initiated requests). The SDK negotiates modern
  and handshake protocol eras (default handshake `2025-11-25`; latest modern
  `2026-07-28`), so clients choose.
- **Alternatives considered**: stateful sessions (in-memory session ownership,
  expiry, and 503 behavior for no benefit); SSE streaming (needed only for
  server-initiated messages, which these tools do not use); pinning a protocol
  version (reduces client compatibility); disabling DNS-rebinding protection
  (unsafe and unnecessary for loopback).
- **Consequence**: No session endpoint semantics, no resumable streams, no
  server-to-client requests. Request bodies remain capped by the SDK default
  (4 MiB), which is ample for tool arguments.

## R3. HTTP process: Rack app served by Puma

- **Decision**: Build a small Rack app that delegates `/mcp` to the transport
  and returns `404` for every other path. Run it with
  `Puma::Configuration` + `Puma::Launcher` bound to the validated loopback host
  and port (default `127.0.0.1:9393`), with a fixed `0:8` thread pool so at most
  eight analyses execute concurrently and excess requests wait in the server
  queue. Wrap it with `Rack::CommonLogger` for access lines on stderr, and
  pre-flight the address with a temporary `TCPServer` so bind failures become
  actionable errors. Impose no server-side analysis timeout; clients own their
  request timeouts, and a client disconnect discards the response while the
  analysis may finish in the background. On `SIGINT`/`SIGTERM`, stop accepting
  requests, allow in-flight requests to complete without partial artifacts,
  abandon responses for disconnected clients, and exit 0.
- **Rationale**: The transport is documented as a standard Rack app. Puma is
  multi-threaded, handles concurrent requests, and provides graceful signal
  handling; its configuration/launcher API avoids adding `rackup`. Serving only
  `/mcp` makes the endpoint explicit and gives a predictable 404 elsewhere. A
  fixed eight-thread pool bounds CPU/memory for large analyses while satisfying
  "20 submitted concurrently" through queueing.
- **Alternatives considered**: `Rackup::Handler.get("puma")` (the SDK example;
  works but adds the `rackup` dependency and hides the launcher); WEBrick
  (single-threaded, fails the concurrency intent); Rails/Sinatra (unnecessary
  framework); binding `0.0.0.0` (violates the local-only spec); an unbounded
  pool (resource spikes); a server-side timeout or 503-on-queue-full (out of
  scope, risks aborting legitimate long analyses; deferred to the roadmap).
- **Consequence**: `puma` and `rack` become runtime dependencies. Puma `>= 6`,
  `< 9` supports Ruby `>= 3.0`, compatible with the project's `>= 3.1`. A
  subprocess integration test verifies that `SIGTERM`/`SIGINT` stop the server
  and exit with status 0; if Puma's launcher exits differently, the runner will
  own signal handling via launcher events.

## R4. Tool surface and response contract

- **Decision**: Two tools:
  - `analyze_project` (read-only): `paths` (required, non-empty array), plus the
    CLI analysis settings `grouping`, `exclude`, `config`,
    `threshold_distance`, `threshold_afferent`, `threshold_efferent`, and
    `fail_above_distance`. Returns `Report::Payload` (schema 1.0) plus an
    `mcp` object with `warnings` and `gate`, and a text block containing the
    terminal summary plus warnings/gate text.
  - `export_report`: the same analysis settings plus required `format`
    (`summary`/`json`/`csv`/`html`), optional `output`, and optional
    `report_title`. Without `output` (or with `output: "-"`) the artifact is the
    text content; with `output` the artifact is written atomically and the
    response carries the destination and byte size.
- **Rationale**: Analysis (machine-readable data) and export (a document) are
  different user intents and different response shapes; two focused tools give
  agents clearer descriptions and schemas than one flag-switched tool. Reusing
  `Report::Payload` guarantees parity with JSON/CSV/HTML. The `mcp` object keeps
  adapter-only data (`warnings`, `gate`) out of the documented schema 1.0.
- **Alternatives considered**: one generic `analyze` tool with a format flag
  (mixed response shapes, poorer discovery); one tool per CLI flag (noise);
  a new MCP-specific result schema (drift risk); returning only text (agents
  cannot reason over metrics reliably).
- **Consequence**: Tool names/schemas are fixed in
  `contracts/mcp-tools.md`. `additionalProperties: false` rejects unknown
  arguments at the protocol layer.

## R5. Configuration precedence shared with the CLI

- **Decision**: Add `Configuration.load(path: nil, working_directory: Dir.pwd)`
  to centralize "explicit file, else `.package_metrics.yml` in the working
  directory, else defaults". `CLI` and `Mcp::Request` both use it, then apply
  the existing `with_overrides`. Tool parameters override the file; `exclude`
  is additive; `paths` replace file paths (and are required by the tool).
  Configuration warnings travel in the result's `mcp.warnings`. When the tool
  supplies `fail_above_distance`, also set `thresholds.distance` to it, exactly
  like the CLI's `effective_thresholds`; a file-only `fail_above_distance` does
  not alter `thresholds.distance`, preserving CLI behavior.
- **Rationale**: Precedence is subtle and already tested; duplicating it in the
  adapter would drift. `Configuration.load` is a small, behavior-preserving
  extraction on the configuration layer.
- **Alternatives considered**: invoke the CLI and parse its output (couples
  protocols, loses structure); duplicate the loader in `Mcp` (drift); make
  `CLI` methods public (leaks CLI internals into the adapter).
- **Consequence**: Existing CLI configuration tests remain the regression
  contract; new `Configuration.load` tests cover default discovery, explicit
  paths, and missing files.

## R6. Ruby-path validation before analysis

- **Decision**: `Mcp::PathValidator` performs the spec's upfront validation
  without changing `Analysis`:
  1. `paths` is non-empty.
  2. Every path exists and is a directory or a file ending in `.rb`; otherwise
     raise `PathError` identifying the path.
  3. At least one supplied path yields a Ruby file. Use
     `Parser::FileDiscovery.new(root:, paths:, excludes: []).call` (glob only,
     no reads) so validation matches the analyzer's discovery semantics.
  4. If Ruby files exist but configured exclusions or grouping empty the result,
     keep the CLI's zero-package success.
- **Rationale**: The CLI's `Analysis#validate_paths!` only checks existence, and
  FR-024 forbids changing CLI behavior. Reusing `FileDiscovery` keeps
  directory/extension/symlink semantics aligned with the real analysis and
  avoids a second, divergent glob implementation.
- **Alternatives considered**: add `.rb` checks to `Analysis` (changes CLI
  behavior); use `Dir.glob` directly (may diverge from `FileDiscovery`); read
  and parse files to prove they are Ruby (violates the no-extra-read/parse
  intent); reject every empty directory even alongside valid paths (spec says
  reject only when *none* of the supplied paths contains Ruby).
- **Consequence**: One extra directory walk per call (glob metadata only). It is
  measured in the adapter benchmark and is dominated by parsing.

## R7. Atomic export writes

- **Decision**: `Mcp::DestinationWriter` creates missing parent directories,
  writes the artifact to a uniquely named temporary file **in the destination
  directory** using `File::WRONLY | File::CREAT | File::EXCL`, closes it, and
  renames it over the destination. On failure it removes the temporary file and
  raises `PackageMetrics::Error` with `cannot write <path>: <reason>`. Return the
  artifact's byte size. **Only atomic replacement and last-write-wins are
  guaranteed**; permission bits, ownership, and symbolic-link behavior are
  explicitly not promised and callers must not rely on them.
- **Rationale**: Same-directory rename is atomic on POSIX, so readers never see
  a partial file; `EXCL` prevents temp-name collisions between concurrent
  requests; last completed write wins. The user chose to keep the contract small
  rather than promise cross-platform permission or symlink policies.
- **Alternatives considered**: direct `File.write` (partial files on failure);
  preserving existing permission bits and following symlinks (rejected by the
  user in favor of no guarantees); a process-wide lock (shared state,
  serialization); rejecting concurrent writes (worse UX and hard to detect
  reliably); `Tempfile` with default `0600` (a permission behavior that would
  need a guarantee).
- **Consequence**: Windows rename semantics, permissions, ownership, and
  symlinks are outside the contract. Concurrent writes leave a complete previous
  or new artifact, never a mix. Permission/symlink policies are a roadmap item.

## R8. Error results, logging, and stdout purity

- **Decision**: Convert `PackageMetrics::PathError` and
  `PackageMetrics::ConfigurationError` into `MCP::Tool::Response` objects with
  `error: true` and structured
  `{ "error": { "code": ..., "message": ... } }`. Codes:
  `invalid_path`, `invalid_request`, `write_error`, `internal_error`. Unexpected
  exceptions become `internal_error` with a generic message; the exception class,
  message, and first backtrace line go to stderr via the server's
  `exception_reporter`. Never print tool results, source contents, or stack
  traces to stdout. In stdio mode, stdout is protocol-only; all diagnostics use
  stderr. Log each tool call's outcome (tool name + success/error) to stderr.
- **Rationale**: Agents need actionable, machine-parsable failures; operators
  need diagnostics without corrupting the stdio protocol or leaking source
  contents. The SDK's default exception reporter is a no-op, so an explicit
  stderr reporter is required for observability.
- **Alternatives considered**: raise through JSON-RPC (turns user mistakes into
  protocol errors); include backtraces in tool results (noisy, leaks paths);
  log to stdout (breaks stdio framing); silent failures (unobservable).
- **Consequence**: Error text is sanitized (existing analysis already removes the
  root path from parser messages). HTTP access lines come from
  `Rack::CommonLogger`; tool-level lines come from the adapter.

## R9. CLI integration and defaults

- **Decision**: Add `package-metrics mcp [--transport http|stdio] [--host HOST]
  [--port PORT] [-h|--help]`. Defaults: `http`, `127.0.0.1`, `9393`; endpoint
  `http://127.0.0.1:9393/mcp`. Only loopback hosts (`127.0.0.1`, `localhost`,
  `::1`) are accepted; any other host, an invalid port, an invalid transport, or
  `--host`/`--port` with stdio exits 2 with an actionable message and no stack
  trace. `--help` exits 0. The top-level help lists the new command. `CLI`
  lazily requires `package_metrics/mcp` when dispatching `mcp`.
- **Rationale**: A subcommand keeps the adapter separate from `analyze` and
  matches the existing `analyze` command shape. Port 9393 matches the SDK's
  example and avoids the common Rack 9292. Loopback validation happens before
  any bind attempt.
- **Alternatives considered**: a second executable (extra packaging surface);
  `analyze --mcp` (mixes unrelated modes); no default transport (extra friction);
  allowing `0.0.0.0` (violates FR-018).
- **Consequence**: `CLI#usage_text` gains one line; CLI specs cover help and
  dispatch. The MCP dependency is not loaded for `analyze`.

## R10. Security posture

- **Decision**: HTTP binds loopback only and refuses non-loopback hosts; no
  authentication, TLS, or external exposure in this wave. Keep the SDK's
  Host/Origin validation enabled (403 on failure). Do not add CORS middleware.
  Document external exposure, bearer/OAuth, TLS, multi-user operation,
  configurable concurrency/cancellation, and destination permission/symlink
  policies in the spec's Future Roadmap and the README.
- **Rationale**: The server reads source paths on the operator's machine; safe
  defaults are required. Browser-origin requests are the realistic local attack
  surface (DNS rebinding); the SDK handles them by default. Authentication
  without an external binding adds no local value.
- **Alternatives considered**: pre-shared token now (out of scope per the user;
  adds secret handling); disabling Host/Origin checks (unsafe); CORS `*` (opens
  browser access); binding all interfaces for Docker convenience (violates the
  spec).
- **Consequence**: Docker HTTP requires host networking (R13) rather than a
  non-loopback bind. The README states the posture and its limits explicitly.

## R11. Testing strategy

- **Decision**:
  - Unit specs per adapter object (request normalization, path validation,
    configuration/gate, response envelopes, text report, writer, HTTP app,
    command parsing, tool schemas/call delegation).
  - Contract/integration tests with the official client:
    - `MCP::Client::Stdio` launches `RbConfig.ruby -Ilib bin/package-metrics mcp
      --transport stdio`, calls `connect`/`tools`/`call_tool`, asserts names,
      schemas, structured content, error results, stdout purity, and clean EOF
      exit 0.
    - `MCP::Client::HTTP` (test-only `faraday`) connects to a subprocess on a
      free loopback port, asserts discovery and both tools, invalid input
      results, malformed JSON-RPC/unknown-tool/unsupported-version errors, 404
      outside `/mcp`, Origin/Host rejection, loopback-only startup refusal, 20
      requests submitted concurrently (some queued, all correct), 100
      consecutive invalid requests without restart, logging outcomes, and clean
      `SIGTERM` exit 0.
  - Parity tests compare structured payload fields and exported bytes with
    `Report::Payload`, `Summary`, `JsonExporter`, `CsvExporter`, and
    `HtmlExporter` for the same fixtures/configuration.
  - Readiness is polled with timeouts; subprocesses are always terminated in
    `ensure`; temporary directories isolate destinations. The suite remains
    offline and order-independent.
- **Rationale**: Using the official client exercises the real lifecycle,
  protocol versions, schemas, and error mapping; subprocesses are required for
  stdio (the transport uses global streams) and for signals/ports.
- **Alternatives considered**: hand-written JSON-RPC requests only (misses
  client compatibility and negotiation); in-process stdio by swapping globals
  (fragile, leaks state across specs); no real HTTP server (misses bind/signal/
  Host checks).
- **Consequence**: `faraday` is added to the test group only. HTTP tests must
  tolerate Puma's default thread pool by asserting completion and correctness,
  not wall-clock parallelism.

## R12. Performance measurement

- **Decision**: Add an `mcp_adapter` stage to
  `spec/benchmarks/analysis_benchmark.rb` covering request validation
  (`FileDiscovery` glob), `Payload` construction, analysis text, and gate
  computation for 1,000 synthetic packages. Record the measured overhead and the
  server's end-to-end time in the README alongside the existing analysis
  baseline; assert no regression against the CLI beyond the declared 10% in the
  benchmark review. The concurrency criterion submits 20 requests at once and
  accepts queueing; separate specs cover SC-013 (logging) and SC-014 (atomic
  concurrent exports).
- **Rationale**: The plan declares SC-007, so Principle V requires evidence.
  The adapter adds no parsing; the only new filesystem work is a metadata glob.
- **Alternatives considered**: no measurement (violates Principle V); caching
  analysis results (explicitly out of scope); a hard latency gate in the suite
  (flaky across machines).

## R13. Docker and CI implications

- **Decision**: Run the full suite (including subprocess MCP tests) through
  Docker Compose and CI unchanged. For HTTP from the host on Linux, document
  `docker compose run --rm --network host app ... mcp --transport http` so the
  container shares the host loopback and the server still binds `127.0.0.1`;
  document stdio as the portable option. Do not bind `0.0.0.0` in the container.
- **Rationale**: The constitution requires Docker/CI parity, while the spec
  forbids non-loopback binds. Host networking preserves both on the canonical
  Linux/WSL2 environment.
- **Alternatives considered**: publishing a port with an `0.0.0.0` bind (breaks
  the loopback guarantee; belongs to the external-exposure roadmap); running
  MCP only outside Docker (reduces parity); skipping MCP tests in CI (unacceptable
  quality gate).
- **Consequence**: Quickstart calls out Linux host networking and the portable
  stdio path; CI continues to run `bundle exec rspec` and RuboCop, with the new
  specs included automatically.
