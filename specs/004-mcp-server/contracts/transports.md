# Contract — Transports and CLI

**Feature**: `004-mcp-server` | **Date**: 2026-12-15

## 1. CLI command

```text
package-metrics mcp [--transport http|stdio] [--host HOST] [--port PORT] [-h|--help]
```

| Option | Default | Rule |
|---|---|---|
| `--transport http\|stdio` | `http` | Selects the transport |
| `--host HOST` | `127.0.0.1` | HTTP only; must be `127.0.0.1`, `localhost`, or `::1` |
| `--port PORT` | `9393` | HTTP only; integer `1..65535` |
| `-h`, `--help` | — | Prints usage on stdout and exits 0 |

**Rules**:
- Passing `--host` or `--port` with `--transport stdio` is a usage error.
- A non-loopback host, an invalid port, an invalid transport, unknown options,
  or extra positional arguments exit **2** with an actionable message on
  `stderr` and no stack trace.
- The MCP adapter (and its SDK/Rack/Puma dependencies) is loaded only for this
  subcommand.
- The top-level `package-metrics --help` lists the `mcp` command.

## 2. HTTP transport

### Endpoint and protocol

- URL: `http://<host>:<port>/mcp` (default
  `http://127.0.0.1:9393/mcp`).
- Transport: MCP **Streamable HTTP**, stateless:
  - No `Mcp-Session-Id` is issued or required; every POST is self-contained.
  - Responses are single JSON objects (`application/json`), not SSE streams.
  - Subscription streams (`subscriptions/listen`) are disabled; the server sends
    no server-initiated requests or notifications.
  - Supported MCP protocol eras are negotiated by the SDK (handshake default
    `2025-11-25`; modern `2026-07-28` is served sessionlessly).
- `/mcp` accepts the protocol methods the SDK dispatches (`POST`, `GET`,
  `DELETE`); other methods receive the SDK's method-not-allowed response.
- Every other path returns `404` with `text/plain`.
- Request bodies larger than the SDK default (4 MiB) receive `413`.

### Startup

- Validate the host and port *before* binding.
- Print `MCP server listening on http://<host>:<port>/mcp` on `stderr` (the
  operator console). Nothing is written to stdout.
- Bind failures (address in use, permission denied, invalid address) exit **2**
  with `cannot listen on <host>:<port>: <reason>`, without a stack trace.
- The HTTP server starts in under 5 seconds (SC-006).

### Security

- The process binds **loopback only**. Non-loopback hosts are refused before
  binding; there is no `0.0.0.0` option in this wave.
- DNS-rebinding protection stays enabled with the SDK's loopback `Host` defaults
  (`127.0.0.1`, `::1`, `localhost`). A request with a non-loopback `Host`
  receives `403`.
- An absent `Origin` is accepted (non-browser MCP clients). A present `Origin`
  must be same-origin; unexpected browser origins receive `403`.
- No authentication, TLS, or CORS middleware. External exposure,
  bearer/OAuth tokens, and TLS are deferred to the spec's Future Roadmap.
- Access lines are emitted by `Rack::CommonLogger` on stderr; tool outcomes are
  logged by the adapter. Each tool log line includes the tool name and an
  `ok`/`error` outcome token, and the HTTP startup line includes the endpoint.
  Logs contain no analyzed source contents.

### Concurrency and timeouts

- At most **8** analyses execute concurrently in this wave (fixed; not
  configurable through the CLI). Additional HTTP requests wait in the server
  queue and are **not** rejected solely for concurrency.
- Twenty requests submitted concurrently (connections opened without waiting for
  earlier responses) must all complete correctly, whether executed in parallel
  or queued (SC-004).
- The server imposes **no analysis timeout**. Clients are responsible for their
  own request timeouts. An analysis that outlives the client's timeout continues
  or completes; the client may stop waiting.
- A client disconnect discards the response; the analysis may finish in the
  background, and other requests are unaffected.
- The stdio transport processes frames sequentially on its single connection.
- Configurable concurrency limits, request cancellation, and configurable
  admission control are out of scope for this wave and recorded in the Future
  Roadmap.

### Shutdown

- `SIGINT`/`SIGTERM` trigger a graceful stop: stop accepting new requests,
  allow in-flight requests to complete without partial artifacts, abandon
  responses whose clients already disconnected, close the listener, and exit
  **0**.
- An interrupted request never corrupts subsequent requests or written
  artifacts.

### Protocol errors

- Malformed JSON-RPC, an unknown tool name, and an unsupported protocol version
  return protocol-level JSON-RPC errors; the server remains available for
  subsequent requests.
- Schema-invalid tool arguments are rejected before adapter code runs and do not
  terminate the server.

## 3. stdio transport

- Launch: `package-metrics mcp --transport stdio`.
- Wire format: newline-delimited JSON-RPC 2.0 on the process's standard streams,
  as implemented by the SDK.
- **stdout is protocol-only**: no startup banners, logs, summaries, or exported
  artifacts are written there. All diagnostics go to `stderr`.
- stderr may contain: the startup diagnostic, tool outcome lines, configuration
  warnings, and unexpected-error details.
- End of input (EOF) closes the transport, ends the process normally, and exits
  **0** (FR-021). A single malformed or failing request produces an error
  response and the loop continues while input remains open.
- Each response is correlated with its request; protocol framing is never mixed
  with logs.
- Client-side interrupts are handled by the SDK's stdio transport; the contract
  for graceful termination in this mode is EOF.

## 4. MCP client configuration

### HTTP (Claude Code)

```sh
claude mcp add --transport http package-metrics http://127.0.0.1:9393/mcp
```

Equivalent `.mcp.json`:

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

Start the server first:

```sh
bundle exec bin/package-metrics mcp --transport http
```

### stdio (Claude Code and clients that launch processes)

```sh
claude mcp add package-metrics -- \
  bundle exec bin/package-metrics mcp --transport stdio
```

Equivalent `.mcp.json` (absolute `cwd` recommended):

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

Other MCP clients use the same command/args or HTTP URL in their own
configuration format. The server's working directory determines relative paths
and default `.package_metrics.yml` discovery.

## 5. Protocol examples (`curl`, HTTP mode)

Initialize (handshake lifecycle):

```sh
curl -s http://127.0.0.1:9393/mcp \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -d '{
    "jsonrpc": "2.0",
    "id": 1,
    "method": "initialize",
    "params": {
      "protocolVersion": "2025-11-25",
      "capabilities": {},
      "clientInfo": { "name": "curl", "version": "1.0" }
    }
  }'
```

Notify initialized and list tools:

```sh
curl -s http://127.0.0.1:9393/mcp \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -H 'MCP-Protocol-Version: 2025-11-25' \
  -d '{"jsonrpc":"2.0","method":"notifications/initialized"}'

curl -s http://127.0.0.1:9393/mcp \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -H 'MCP-Protocol-Version: 2025-11-25' \
  -d '{"jsonrpc":"2.0","id":2,"method":"tools/list"}'
```

Call `analyze_project`:

```sh
curl -s http://127.0.0.1:9393/mcp \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -H 'MCP-Protocol-Version: 2025-11-25' \
  -d '{
    "jsonrpc": "2.0",
    "id": 3,
    "method": "tools/call",
    "params": {
      "name": "analyze_project",
      "arguments": { "paths": ["lib"], "fail_above_distance": 0.7 }
    }
  }'
```

Because HTTP mode is stateless, a new POST does not depend on a previous one;
clients that negotiate the modern lifecycle use the SDK's sessionless envelope.

## 6. Exit codes

| Code | HTTP mode | stdio mode |
|---|---|---|
| `0` | Clean shutdown after signal; help | EOF; help |
| `2` | Usage error, non-loopback host, invalid port/transport, bind failure | Usage error, invalid transport |
| other | Unexpected failure from the HTTP stack (message on stderr) | SDK-managed (e.g., interrupt) |

Tool failures are **not** process exits: they are `isError` responses.

## 7. Docker

- Tests, RuboCop, and the example analysis run through Docker Compose as today.
- For HTTP from the host on Linux, preserve loopback by sharing the host network:

```sh
docker compose run --rm --network host app \
  bundle exec bin/package-metrics mcp --transport http
```

- stdio is the portable container path; the MCP client must launch an
  interactive container process (for example `docker compose run --rm -T app
  bundle exec bin/package-metrics mcp --transport stdio`).
- Do not bind `0.0.0.0` inside the container; external exposure belongs to the
  Future Roadmap.
