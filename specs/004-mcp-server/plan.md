# Implementation Plan: MCP Server for Agent Access

**Branch**: `004-mcp-server` | **Date**: 2026-12-15 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/004-mcp-server/spec.md`

## Summary

Add a local MCP server that exposes PackageMetrics' static architecture analysis
to AI agents as two tools — `analyze_project` (structured analysis payload plus a
human-readable summary) and `export_report` (summary, JSON, CSV, or self-contained
HTML, returned inline or written atomically) — over two transports: **Streamable
HTTP** on `127.0.0.1:9393/mcp` (loopback only) and **stdio**. The server is a new
edge adapter over the existing `PackageMetrics.analyze` pipeline: metric
definitions, parser, graph, exporters, and CLI outputs are unchanged. A new
`package-metrics mcp` subcommand starts either transport, lazily loading the MCP
dependencies. The adapter validates that every supplied path exists and is a
directory or `.rb` file and that at least one contains Ruby files, reuses the
CLI's configuration precedence (surfacing warnings in the result), reports the
distance gate as data, keeps stdio stdout protocol-only, and performs no caching.
HTTP analyses are bounded at a fixed 8 concurrent with excess requests queued;
the server imposes no analysis timeout, and export destinations guarantee only
atomic replacement and last-write-wins (permissions/ownership/symlinks are not
promised). External exposure and authentication are out of scope and recorded in
the spec's Future Roadmap.

## Technical Context

**Language/Version**: Ruby `>= 3.1` (canonical Docker image `ruby:3.3-slim`).
**Primary Dependencies**: runtime `mcp ~> 1.13` (official MCP Ruby SDK, Apache-2.0,
Ruby `>= 2.7`, runtime dependency `json_schemer >= 2.4`), `rack >= 3.0`,
`puma >= 6.0, < 9` (multi-threaded Rack server for HTTP mode); existing
`prism ~> 1.0` and `csv`; standard library `json`, `yaml`, `optparse`,
`fileutils`, `tempfile`, `socket`, `pathname`, `rbconfig`. Development:
`faraday ~> 2.0` (drives the official `MCP::Client::HTTP` in integration tests),
plus the existing `rspec`, `factory_bot`, `rubocop`, `rubocop-rspec`, `rake`,
`simplecov`, `benchmark-ips`, `stackprof`.
**Storage**: filesystem only. Analysis is in memory; exported artifacts are
written atomically (temporary file in the destination directory plus rename).
No database, no cross-call cache, no session store (HTTP runs stateless).
**Testing**: RSpec + FactoryBot + real fixtures + the official MCP client
(`MCP::Client::Stdio` and `MCP::Client::HTTP`) against a real server process,
plus `Rack::MockRequest` contract tests; concurrency tests submit 20 requests
concurrently and accept queueing; logging and atomic-export criteria have
dedicated specs; 100% line coverage over `lib/` retained; suite stays offline and
order-independent.
**Target Platform**: Ruby gem + CLI + local MCP server. HTTP Streamable transport
at `http://127.0.0.1:9393/mcp`; stdio over the process's standard streams.
Clients are MCP-capable agents on the same machine. No external network exposure.
**Project Type**: Ruby library/CLI with a new local protocol-server adapter.
**Performance Goals**: existing analysis target unchanged (1,000 files < 60 s via
the server, within 10% of the CLI, SC-007); HTTP ready in under 5 s (SC-006);
20 requests submitted concurrently complete correctly whether executed in
parallel or queued (SC-004); server survives 100 consecutive invalid requests
without restart (SC-005).
**Constraints**: HTTP binds loopback only and refuses non-loopback hosts; no
authentication or external access in this wave; HTTP analyses are bounded at a
fixed 8 concurrent with excess requests queued and no server-side analysis
timeout (clients own timeouts); stdio stdout carries protocol frames only; tool
results deterministic with stable ordering; exports byte-identical to the CLI;
atomic writes never leave partial artifacts, with only atomic replacement and
last-write-wins guaranteed (permissions/ownership/symlinks are not promised);
no source contents in logs; no changes to CLI analyze behavior or report
content; each call re-analyzes (no cache); HTTP shutdown drains in-flight
requests (no partial artifacts), abandons disconnected responses, and exits 0.
**Scale/Scope**: projects with 1,000+ files and hundreds to thousands of
packages; two tools; four export formats; one local operator; single process.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status | How the plan satisfies it |
|---|---|---|---|
| I. Correct and Explainable Metrics (NON-NEGOTIABLE) | Martin's formulas, determinism, reference tests, documented limitations | **PASS** | The server calls the existing `PackageMetrics.analyze`; no metric, parser, or graph code changes (FR-024). Structured results reuse `Report::Payload` (schema 1.0), so MCP, JSON, CSV, HTML, and summary cannot diverge (SC-002/SC-003). Determinism tests cover tool payload ordering, warnings, and gate output. Path validation is adapter-only and does not alter analysis. |
| II. Layered Architecture | `CLI → Parser → Graph → Metrics → Report`; domain without I/O | **PASS** | `PackageMetrics::Mcp` is a new edge adapter beside `CLI`, depending inward only. Domain objects (`Package`, `DependencyGraph`, `AnalysisResult`) are untouched and know nothing about MCP or I/O. `CLI` dispatches to a separate `Mcp::Command`; no conditionals accumulate in existing analysis classes. I/O (working directory, streams, clock-free) is injected into the edge objects. |
| III. Clean Code, SOLID, Justified Patterns | SRP, clear names, no magic, patterns only for real variation | **PASS** | Small objects with one reason to change: `Command`, `Server`, `Service`, `Request`, `PathValidator`, `Gate`, `Response`, `TextReport`, `DestinationWriter`, `HttpApp`, `HttpRunner`, `StdioRunner`, and two tool objects. Named constants for transports, defaults, formats, schema limits, and error codes. No speculative Strategy/Factory: two concrete tools and two concrete transports. Exceptions signal failure; tool errors are converted at the edge. |
| IV. RSpec Tests as Contract | Red-Green-Refactor, FactoryBot, real fixtures, integration | **PASS** | Spec-first per object. Existing factories build domain results; real fixtures (`clean_layers`, `invalid_files`, `empty_scope`, etc.) drive end-to-end parity. Official MCP client tests exercise `initialize`/`tools/list`/`tools/call` over both transports; subprocess tests cover startup, loopback refusal, shutdown, and stdout purity. New behavior has no untested path; 100% line coverage gate remains. |
| V. Measured Performance | Single parse, `O(V+E)`, benchmark when a target exists | **PASS** | The plan declares SC-007, so an MCP adapter stage (validation + payload + summary) is added to `spec/benchmarks/analysis_benchmark.rb` and recorded in the README. Path validation reuses `Parser::FileDiscovery` (glob only, no file reads); each call parses files at most once inside the existing analysis; no cross-call cache. Concurrency test verifies independent results. |
| VI. Self-Contained Report and ERB Frontend | ERB, embedded assets, no network, escaped, deterministic, golden tests | **PASS** | `export_report` delegates to the existing `Summary`, `JsonExporter`, `CsvExporter`, and `HtmlExporter`; no template, markup, or escaping changes. Existing golden-file tests remain the contract, and MCP parity tests assert byte-identical artifacts. HTML stays self-contained and offline. |
| VII. Reproducible Environment with Docker | Dockerfile, Compose, example project, local/CI parity | **PASS** | New gems are pinned in `Gemfile.lock`; the Docker image already has `build-essential` for `nio4r`/`json_schemer`. The suite (including subprocess MCP tests) runs through Docker Compose and CI. Quickstart documents HTTP via Linux host networking (`--network host`) so the server still binds loopback, and stdio as the portable alternative. The example project analysis command is unchanged. |

**Result**: all gates **PASS**; **Complexity Tracking** has no violations. The
only added complexity is the transport stack required by the feature: the MCP SDK
and a Rack/Puma server for HTTP. They are isolated in the `Mcp` adapter, loaded
only for the `mcp` subcommand, and justified in R1–R3 of `research.md`.

## Phase 0 — Research Summary

Full decisions live in [`research.md`](./research.md). Key outcomes:

- **R1**: Use the official `mcp` gem (1.13.x) instead of implementing the
  protocol; it provides tool schemas, structured content, error results, and
  both transports.
- **R2**: HTTP uses `MCP::Server::Transports::StreamableHTTPTransport` in
  **stateless** mode with **JSON responses** and subscription streams disabled;
  stdio uses `MCP::Server::Transports::StdioTransport`. DNS-rebinding protection
  stays enabled with the SDK's loopback Host defaults.
- **R3**: Run HTTP with Puma's public launcher (Rack app), avoiding an extra
  `rackup` dependency; bind `127.0.0.1` (or `localhost`/`::1`) on port 9393,
  serve only `/mcp`, and bound the thread pool at 8 with excess requests queued;
  no server-side analysis timeout; shutdown drains in-flight requests, abandons
  disconnected responses, and exits 0.
- **R4**: Two tools, `analyze_project` and `export_report`, with JSON Schemas and
  agent-oriented descriptions; the analysis result is `Report::Payload` plus an
  `mcp` object holding `warnings` and `gate`.
- **R5**: Extract `Configuration.load` for default-file discovery shared by CLI
  and MCP; all other precedence uses the existing `with_overrides`.
- **R6**: Validate Ruby inputs in the adapter via `Parser::FileDiscovery`, not in
  `Analysis`, preserving CLI behavior and the spec's two empty-scope rules.
- **R7**: Write exports with a same-directory temporary file plus rename; last
  completed write wins; no partial artifacts. Only atomicity and last-write-wins
  are promised; permissions, ownership, and symlinks are explicitly not
  guaranteed.
- **R8**: Convert `PackageMetrics::Error` into `isError` tool results; map
  unexpected exceptions to a generic error and log details to stderr only.
- **R9**: Add `package-metrics mcp` with `--transport`, `--host`, `--port`;
  default HTTP on 9393; host must be loopback; errors exit 2 without a stack.
- **R10**: Local-only security posture; no auth/external bind; roadmap recorded.
- **R11**: Test with the official MCP client over both transports, subprocess
  lifecycle tests, and `Rack::MockRequest` contract tests; `faraday` is test-only.
- **R12**: Measure adapter overhead; no analysis regression beyond the declared
  tolerance. The concurrency criterion submits 20 requests at once and accepts
  queueing; logging and atomic-export acceptance are measured by SC-013/SC-014.
- **R13**: Docker HTTP requires Linux `--network host` to preserve loopback;
  stdio or local execution are the portable paths.

## Phase 1 — Design Summary

- **Data model**: [`data-model.md`](./data-model.md) defines the normalized
  request, path-validation rules, effective configuration, the analysis envelope
  (`Payload` + `mcp.warnings` + `mcp.gate`), the export artifact, error results,
  server settings (including the fixed 8-concurrent limit and no analysis
  timeout), and tool definitions.
- **Contracts**: [`contracts/mcp-tools.md`](./contracts/mcp-tools.md) fixes tool
  names, JSON Schemas, parameter semantics, response shapes, ordering, error
  codes, and the export destination guarantee boundary;
  [`contracts/transports.md`](./contracts/transports.md) fixes CLI syntax,
  endpoint, transport behavior, concurrency/timeout policy, security rules,
  client configuration, and exit codes.
- **Quickstart**: [`quickstart.md`](./quickstart.md) covers local HTTP, stdio,
  Claude Code/`.mcp.json` configuration, `curl` protocol checks, Docker
  workflows, and validation against SC-001–SC-012.
- **Agent context**: `CLAUDE.md` points to this plan.

### Post-design re-evaluation (Phase 1)

- The adapter remains outside the analysis layers; `PackageMetrics.analyze` and
  every exporter are called through their public contracts.
- `Report::Payload` is the single structured source; the MCP envelope only adds
  `mcp.warnings` and `mcp.gate`, preventing schema drift (SC-002/SC-003).
- Stdio stdout purity is guaranteed structurally: the SDK owns stdout, the
  adapter writes diagnostics only to stderr, and no exporter output is written
  to the process stream (inline exports return through the tool response).
- Loopback-only is enforced twice: host validation before startup and the SDK's
  Host/Origin checks on every HTTP request.
- HTTP concurrency is bounded at 8 with excess requests queued, no server-side
  analysis timeout, and 20-submitted-request acceptance; logging and atomic
  export have explicit SC-013/SC-014.
- Atomic writes plus stateless requests keep concurrent calls independent
  (FR-015/FR-028); destination guarantees stop at atomic replacement and
  last-write-wins (FR-030).
- Shutdown drains in-flight requests without partial artifacts, abandons
  disconnected responses, and exits 0; stdio EOF exits 0 with protocol-only
  stdout.
- No new metric/report semantics; all gates remain **PASS**.

## Project Structure

### Documentation (this feature)

```text
specs/004-mcp-server/
├── plan.md              # This file
├── research.md          # Phase 0 decisions
├── data-model.md        # Entities, validation, invariants
├── quickstart.md        # Local HTTP/stdio/Docker validation
├── contracts/
│   ├── mcp-tools.md     # Tool names, schemas, responses, errors
│   └── transports.md    # CLI, HTTP, stdio, security, client config
└── tasks.md             # Phase 2 output (/speckit-tasks — not created here)
```

### Source Code (repository root)

```text
lib/package_metrics/
├── cli.rb                              # + `mcp` dispatch (lazy require), usage line
├── configuration.rb                    # + Configuration.load (shared default discovery)
└── mcp.rb                              # adapter entry point / requires
└── mcp/
    ├── command.rb                      # `mcp` options, validation, transport selection
    ├── server.rb                       # builds ::MCP::Server, registers tools, logger
    ├── service.rb                      # analyze/export orchestration + error mapping
    ├── request.rb                      # normalize/validate arguments, build configuration
    ├── path_validator.rb               # FR-027 Ruby-path validation via FileDiscovery
    ├── gate.rb                         # gate outcome (configured, threshold, violated, names)
    ├── response.rb                     # ::MCP::Tool::Response builders
    ├── text_report.rb                  # Summary + warnings + gate text
    ├── destination_writer.rb           # atomic exports; last-write-wins; no permission/symlink guarantees
    ├── http_app.rb                     # /mcp routing, 404 elsewhere
    ├── http_runner.rb                  # loopback validation, Puma launcher, 8-thread pool, no timeout
    ├── stdio_runner.rb                 # StdioTransport.open
    └── tools/
        ├── analysis.rb                 # analyze_project name/description/schema/call
        └── export.rb                   # export_report name/description/schema/call

package-metrics.gemspec                 # + mcp, rack, puma runtime dependencies
Gemfile                                 # + faraday (test only)
bin/package-metrics                     # unchanged; dispatches through CLI

spec/
├── package_metrics/mcp/
│   ├── command_spec.rb                 # options, defaults, loopback refusal, exit codes
│   ├── request_spec.rb                 # normalization, schema semantics, precedence
│   ├── path_validator_spec.rb          # missing/non-.rb/empty-directory/valid cases
│   ├── gate_spec.rb                    # configured/not, violated/passed, ordering
│   ├── response_spec.rb                # analysis/inline/written/error envelopes
│   ├── text_report_spec.rb             # summary + warnings + gate, determinism
│   ├── destination_writer_spec.rb      # atomic success, overwrite, unwritable paths
│   ├── http_app_spec.rb                # /mcp delegation, 404, method passthrough
│   ├── http_runner_spec.rb             # loopback, bind errors, thread pool, signals
│   ├── server_spec.rb                  # tool registration and instructions
│   ├── service_spec.rb                 # analyze/export, errors, unexpected exceptions
│   ├── stdio_runner_spec.rb            # EOF return, stderr-only diagnostics
│   └── tools/
│       ├── analysis_spec.rb            # schema and call delegation
│       └── export_spec.rb              # schema and call delegation
├── integration/
│   ├── mcp_stdio_spec.rb               # official stdio client, stdout purity, EOF exit
│   ├── mcp_http_spec.rb                # official HTTP client, analysis flow
│   ├── mcp_parity_spec.rb              # tool payload/artifacts vs CLI outputs
│   ├── mcp_security_spec.rb            # loopback/Origin/Host/404/command exit codes
│   ├── mcp_concurrency_spec.rb         # 20 submitted, 8-concurrent queueing
│   ├── mcp_shutdown_spec.rb            # drain, signals, EOF, stdout purity
│   ├── mcp_logging_spec.rb             # startup/outcome logs, no source contents
│   └── mcp_configuration_spec.rb       # config precedence, warnings, gate parity
├── support/
│   └── mcp_server_helpers.rb           # free ports, subprocess lifecycle, MCP clients
└── benchmarks/analysis_benchmark.rb    # + MCP adapter stage

README.md                               # MCP usage, tools, transports, security, limitations
```

**Structure Decision**: Single Ruby gem with one new adapter namespace
(`lib/package_metrics/mcp/`). The adapter mirrors the CLI's role at the edge:
`Mcp::Command` parses transport options, `Mcp::Server` builds the SDK server,
`Mcp::Service` orchestrates requests, and the runners own process I/O. No new
domain layer is introduced; dependencies still point inward.

## Complexity Tracking

No constitution violations. The new runtime dependencies are limited to the
requested feature and isolated behind `PackageMetrics::Mcp`:

| Added dependency | Why needed | Simpler alternative rejected because |
|---|---|---|
| `mcp ~> 1.13` | Official protocol implementation, schemas, structured content, error results, both transports | Implementing JSON-RPC 2.0, Streamable HTTP, lifecycle negotiation, and stdio framing by hand is error-prone and outside the product's value |
| `rack >= 3.0` | The SDK's HTTP transport is a Rack app | No HTTP transport without Rack semantics (the SDK requires it) |
| `puma >= 6.0, < 9` | Multi-threaded local HTTP server; handles concurrent requests and graceful signals | WEBrick is single-threaded (fails the concurrency contract) and a hand-rolled server adds security risk |
| `faraday ~> 2.0` (test only) | Drives the official `MCP::Client::HTTP` in integration tests | Raw JSON-RPC tests would not exercise the SDK's lifecycle negotiation and client compatibility |
