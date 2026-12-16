# Quickstart — MCP Server for Agent Access

**Feature**: `004-mcp-server` | **Date**: 2026-12-15

This guide validates the feature end to end: local HTTP and stdio servers, MCP
client configuration, both tools, parity with the CLI, loopback-only security,
concurrency, and clean shutdown.

## Prerequisites

- Ruby `>= 3.1`, or Docker + Docker Compose.
- A MCP-compatible client (Claude Code is used in the examples; any client that
  supports Streamable HTTP or stdio works).
- A Ruby project to analyze; the repository's `examples/simple_app` is enough.

## 1. Install and run the quality gates

Local Ruby:

```sh
bundle install
bundle exec rspec
bundle exec rubocop
```

Docker (canonical environment):

```sh
docker compose build
docker compose run --rm app bundle exec rspec
docker compose run --rm app bundle exec rubocop
```

Both must be green. The MCP integration specs launch real server processes over
stdio and loopback HTTP, so this also verifies ports, signals, and stdout purity.

## 2. Start the HTTP server (local)

From the project root you want to analyze:

```sh
bundle exec bin/package-metrics mcp --transport http
```

Expected on `stderr` (stdout stays empty):

```text
MCP server listening on http://127.0.0.1:9393/mcp
```

Options:

```sh
bundle exec bin/package-metrics mcp --transport http --host localhost --port 9393
```

Only `127.0.0.1`, `localhost`, and `::1` are accepted. Any other host exits `2`
with a loopback message.

### Configure an HTTP client (Claude Code)

```sh
claude mcp add --transport http package-metrics http://127.0.0.1:9393/mcp
```

Or add to `.mcp.json`:

```json
{
  "mcpServers": {
    "package-metrics": {
      "type": "http",
      "url": "http://127.0.0.1:9393/mcp"
    }
  }
}
```

Ask the agent to list tools; it should discover `analyze_project` and
`export_report`, each with a full input schema.

## 3. Start the stdio server (client-launched)

No port is needed. The client launches the process:

```sh
claude mcp add package-metrics -- \
  bundle exec bin/package-metrics mcp --transport stdio
```

Or `.mcp.json`:

```json
{
  "mcpServers": {
    "package-metrics": {
      "command": "bundle",
      "args": ["exec", "bin/package-metrics", "mcp", "--transport", "stdio"],
      "cwd": "/absolute/path/to/project"
    }
  }
}
```

stdout carries JSON-RPC frames only; diagnostics go to stderr. Closing stdin
ends the process with exit `0`.

## 4. Call the tools

### Analyze (`analyze_project`)

Arguments:

```json
{ "paths": ["lib"], "grouping": "namespace", "fail_above_distance": 0.7 }
```

Expect:

- A text block with the terminal summary, warnings (if any), and a distance-gate
  line.
- Structured content: the schema-1.0 payload (`analysis`, `overview`,
  `packages`, `ranking`, `skipped_files`, `threshold_statuses`) plus
  `mcp.warnings` and `mcp.gate`.

Compare with the CLI:

```sh
bundle exec bin/package-metrics analyze lib --format json --output -
```

Every metric value must match; `packages` ordering must match name order.

### Export inline (`export_report`)

Arguments:

```json
{ "paths": ["lib"], "format": "json" }
```

The tool text content is the JSON document; structured content reports
`format`, `media_type`, `destination: null`, and `byte_size`.

### Export to a file (`export_report`)

Arguments:

```json
{ "paths": ["lib"], "format": "html", "output": "tmp/architecture.html" }
```

Expect a confirmation such as:

```text
Wrote html report to tmp/architecture.html (2631403 bytes).
```

Open the file from the filesystem with the network disabled; it must render
completely, matching the CLI:

```sh
bundle exec bin/package-metrics analyze lib --format html \
  --output tmp/architecture-cli.html
cmp tmp/architecture.html tmp/architecture-cli.html
```

## 5. Validate the error and security behavior

- Missing path / non-Ruby file / directory with no Ruby files:

  ```json
  { "paths": ["README.md"] }
  ```

  Expect an `isError` result with code `invalid_path`; the server keeps running.

- Invalid grouping or format: `isError` with code `invalid_request`.

- Non-loopback host:

  ```sh
  bundle exec bin/package-metrics mcp --transport http --host 0.0.0.0
  ```

  Expect exit `2` and a loopback message, without a stack trace.

- Browser origin: an HTTP request with `Origin: https://evil.example` must
  receive `403`; a request with no `Origin` works.

- Unknown path: `curl http://127.0.0.1:9393/other` must return `404`.

- Port in use: start a second server on the same port; expect exit `2` with
  `cannot listen on ...`.

## 6. Validate concurrency, logging, and shutdown

- Submit 20 `analyze_project` calls concurrently, without waiting for earlier
  responses (or run the integration spec that does). Some may execute in
  parallel and some may wait for the 8-concurrent limit to free a slot; all must
  return identical, uncontaminated results.
- Confirm the client's own timeout is the only timeout: the server does not
  abort a long analysis. If the client stops waiting, other requests continue to
  work.
- Confirm the server logs the HTTP endpoint at startup and one outcome line per
  tool call to stderr, with no analyzed source contents in the log. In stdio
  mode, stdout must contain only protocol frames.
- Run two `export_report` calls that write to the same destination
  concurrently; the destination must always be a complete artifact (never a
  partial file), and the last completed write wins.
- Send `SIGTERM` (or press Ctrl-C) to the HTTP server; it must stop accepting
  requests, let in-flight requests complete without partial artifacts, abandon
  responses for disconnected clients, and exit `0`.
- Close stdin for the stdio server; it must exit `0` with no extra stdout bytes.

## 7. Docker workflows

Tests and quality gates:

```sh
docker compose run --rm app bundle exec rspec
docker compose run --rm app bundle exec rubocop
```

HTTP from the host on Linux, preserving loopback. Compose v5 `run` no longer
accepts `--network`, so use the built image directly:

```sh
docker build -t package-metrics .
docker run --rm --network host -v "$PWD:/app" -w /app package-metrics \
  bundle exec bin/package-metrics mcp --transport http
```

stdio inside an interactive container (client command):

```sh
docker compose run --rm -T app \
  bundle exec bin/package-metrics mcp --transport stdio
```

Do not bind `0.0.0.0`; external exposure is out of scope and recorded in the
spec's Future Roadmap.

## 8. Validation checklist

| Criterion | How to verify |
|---|---|
| SC-001 | Discover both tools and analyze the example project in at most two calls |
| SC-002 | Compare tool payload metrics with the CLI JSON export for all fixtures |
| SC-003 | `cmp` each exported format against the CLI artifact |
| SC-004 | Submit 20 calls concurrently; parallel or queued, all results are correct |
| SC-005 | Run the 100-invalid-request spec; server still responds |
| SC-006 | Server accepts the first request within 5 seconds |
| SC-007 | Run the 1,000-file benchmark; server end-to-end within 60 s and 10% of CLI |
| SC-008 | Default HTTP accepts loopback only; non-loopback host exits 2 |
| SC-009 | Error specs return actionable messages with no stack traces |
| SC-010 | Analyzed code is never executed; HTML opens offline with no requests |
| SC-011 | Configure a client from this guide and complete a first analysis |
| SC-012 | A stdio client completes a call with stdout carrying only protocol frames |
| SC-013 | Startup endpoint and every tool outcome appear in logs; no source contents |
| SC-014 | Concurrent same-destination exports never leave a partial artifact |

## 9. Recorded deviations

Validated on 2026-12-15 with Ruby 4.0.1 locally and `ruby:3.3-slim` through
Docker Compose:

- **Docker HTTP networking**: Compose v5 rejects `docker compose run
  --network host`. The validated path is `docker run --rm --network host` with
  the built image (see section 7); the container stops gracefully with exit
  `0`.
- **File-only distance gate**: the MCP result honors a `fail_above_distance`
  from the configuration file as structured gate data. The CLI keeps a
  file-only gate out of its analysis payload and exit status, because its exit
  gate is driven by `--fail-above-distance`. Tool-supplied values match the CLI
  exactly. This is documented in the README's MCP section.
- Docker Compose quality gates (`bundle exec rspec`, `bundle exec rubocop`)
  pass with the full suite, including the subprocess MCP integration specs.

## Troubleshooting

| Symptom | Cause / action |
|---|---|
| `EADDRINUSE` / `cannot listen on` | Another process uses the port; choose `--port`. |
| Client gets `403` | Non-loopback `Host` or a browser `Origin`; use the loopback URL and no browser. |
| `invalid_path` | The path does not exist, is not a directory/`.rb` file, or no supplied path contains Ruby. |
| `internal_error` | Check the server's stderr; the tool result intentionally omits details. |
| Large HTML response rejected by the client | Pass an `output` path; the artifact is written atomically and only metadata is returned. |
| A request seems to hang | The server has no analysis timeout; the client's timeout applies. Large projects can take longer; check the server log for the outcome. |
| Destination permissions or symlink look different | Only atomic replacement and last-write-wins are guaranteed; permission bits, ownership, and symlink behavior are not part of the contract. |
| stdio client hangs | Did the server write anything to stdout? Only the SDK's protocol frames may use stdout; diagnostics use stderr. |
