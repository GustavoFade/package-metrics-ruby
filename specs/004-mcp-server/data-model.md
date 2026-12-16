# Data Model — MCP Server for Agent Access

**Feature**: `004-mcp-server` | **Date**: 2026-12-15

The adapter introduces no new analysis domain objects. It normalizes tool
arguments, reuses `PackageMetrics::Configuration` and
`PackageMetrics::Report::AnalysisResult`, and builds protocol-facing views.
Every adapter object is immutable after construction unless it represents an
I/O boundary (`DestinationWriter`, runners).

## Relationship overview

```text
ToolDefinition ──► Tool arguments (Hash)
                         │
                         ▼
                   Mcp::Request ──► PathValidation ──► PackageMetrics.analyze
                         │                                  │
                         │                                  ▼
                         │                          Report::AnalysisResult
                         │                                  │
                         │                 ┌────────────────┴────────────────┐
                         │                 ▼                                 ▼
                         │        Report::Payload                    Summary / exporters
                         │                 │                                 │
                         ▼                 ▼                                 ▼
                   Mcp::Gate      AnalysisEnvelope (Payload + mcp)     ExportArtifact
                         │                 │                                 │
                         └─────────────────┴────────────► Mcp::Response ◄─────┘
                                                              │
                                                              ▼
                                                   MCP::Tool::Response
```

## 1. ToolDefinition

Fixed at build time; registered on the SDK server.

| Field | Type | Rule |
|---|---|---|
| `name` | `String` | `analyze_project` or `export_report`; unique |
| `description` | `String` | Agent-oriented: what it does, when to use it, path/format semantics, inline vs written behavior |
| `input_schema` | `Hash` | JSON Schema object: `type: "object"`, `properties`, `required`, `additionalProperties: false` |

**Rules**:
- Every property has a `description`; defaults and accepted values are stated.
- `paths` is required for both tools and is an array of non-empty strings.
- `format` is required for `export_report`.
- Unknown arguments are rejected by schema validation before adapter code runs.

## 2. Mcp::Request

Normalized, validated view of tool arguments.

| Field | Type | Required | Rule |
|---|---|---|---|
| `paths` | `Array<String>` | yes | At least one non-blank entry; relative to `working_directory` or absolute |
| `grouping` | `:namespace \| :file \| :class \| nil` | no | `nil` keeps configuration/default |
| `excludes` | `Array<String>` | no | Additive to configuration excludes; default `[]` |
| `config_path` | `String \| nil` | no | Explicit configuration file; `nil` discovers `.package_metrics.yml` |
| `thresholds` | `Hash{Symbol => Float/Integer}` | no | `distance` in `[0,1]`; `afferent`/`efferent` integers `>= 0` |
| `fail_above_distance` | `Float \| nil` | no | `[0,1]`; also sets `thresholds[:distance]` when supplied as a tool argument |
| `format` | `:summary \| :json \| :csv \| :html \| nil` | export only | Required for `export_report`; `nil` for `analyze_project` |
| `output` | `String \| nil` | no | Export destination; `nil` or `"-"` means inline |
| `report_title` | `String \| nil` | no | HTML title; empty/blank is an error |
| `working_directory` | `String` | injected | Absolute root for relative paths and default config discovery |

**Validation order**:
1. Normalize argument keys to symbols (the SDK delivers symbol keys at every
   nesting level).
2. Validate `paths` (present, non-empty, non-blank).
3. Resolve the effective `Configuration` (explicit file, default file, or
   defaults) and apply overrides (`paths` replace; `excludes` add; grouping and
   thresholds replace/merge; `fail_above_distance` overrides).
4. Validate Ruby paths (`PathValidation`).
5. Run the analysis.

Errors raise `PackageMetrics::ConfigurationError` or `PackageMetrics::PathError`;
`Mcp::Service` converts them to error responses.

## 3. PathValidation

Adapter-only guard (FR-027), implemented with `Parser::FileDiscovery` and no
file reads.

| Check | Passes when | Failure |
|---|---|---|
| Non-empty paths | at least one entry | `ConfigurationError` |
| Entry exists | `File.exist?` on the expanded path | `PathError`: `path not found: <path>` |
| Entry type | directory, or file ending in `.rb` | `PathError`: `not a Ruby file: <path> ...` |
| Ruby presence | at least one supplied path yields a `.rb` file | `PathError`: `no Ruby files found in the supplied paths: ...` |

**Rules**:
- Exclusions are ignored for the Ruby-presence check (the spec validates before
  exclusions).
- A directory without `.rb` files is tolerated when another supplied path
  contains Ruby files; only "none of the supplied paths contains Ruby" fails.
- Direct `.rb` files always count.
- Ruby files present but exclusions/grouping empty the effective scope keep the
  CLI's zero-package success.

## 4. Effective configuration (reused)

`PackageMetrics::Configuration` supplies `paths`, `excludes`, `grouping`,
`thresholds`, `fail_above_distance`, `report_title`, `report_output`,
`warnings`, and `config_path`. MCP reuses it unchanged.

**Precedence (same as CLI)**: tool parameters > configuration file > defaults.

**Rules**:
- `paths` from the tool replace the file's paths and are mandatory.
- `exclude` is additive to the file's exclusions.
- `grouping`, distance/Ca/Ce thresholds, and `fail_above_distance` override the
  file.
- A tool-provided `fail_above_distance` also sets `thresholds[:distance]` (CLI
  `effective_thresholds` behavior); a file-only `fail_above_distance` does not.
- Warnings are surfaced in the tool result, not only on stderr.
- Empty `paths`, invalid groupings/thresholds, a missing explicit config file,
  or a non-mapping config raise `ConfigurationError`.

## 5. Report::Payload (reused, schema 1.0)

Unchanged structured analysis data:

| Key | Content |
|---|---|
| `schema_version` | `"1.0"` |
| `tool_version` | gem version |
| `analysis` | paths, grouping, excludes, thresholds, fail_above_distance |
| `overview` | package count, average distance, packages above distance, skipped count, zone counts |
| `packages[]` | name, type counts, Ca, Ce, A, I, D, zone, dependencies, dependents |
| `ranking[]` | package names ordered by distance desc, coupling desc, name asc |
| `skipped_files[]` | path, reason, message |
| `threshold_statuses[]` | package, metric, limit, value, status |

Ordering is fixed by `AnalysisResult` (packages by name, skipped by path,
ranking as above); the payload is deterministic.

## 6. AnalysisEnvelope

The `analyze_project` structured content: `Report::Payload` plus one adapter
namespace to avoid changing schema 1.0.

| Key | Type | Rule |
|---|---|---|
| `mcp.warnings` | `Array<String>` | Configuration warnings in their original order; empty when none |
| `mcp.gate.configured` | `Boolean` | `true` when `fail_above_distance` is set |
| `mcp.gate.threshold` | `Float \| nil` | `fail_above_distance` value |
| `mcp.gate.violated` | `Boolean` | `true` when configured and at least one package `D > threshold` |
| `mcp.gate.packages_above_distance` | `Array<String>` | Names in ranking order; empty when not configured or passed |

**Invariants**:
- Every metric value equals the CLI's for the same input/configuration.
- `packages`, `ranking`, `skipped_files`, and `threshold_statuses` are unchanged
  from `Payload`.
- No timestamps, absolute paths derived from the environment, or random values.
- The human-readable text is the terminal summary, followed (when applicable)
  by warnings and a gate line; it never contradicts the structured data.

## 7. ExportArtifact

| Field | Type | Rule |
|---|---|---|
| `format` | `:summary \| :json \| :csv \| :html` | Required |
| `media_type` | `String` | `text/plain`, `application/json`, `text/csv`, or `text/html` |
| `content` | `String` | Rendered artifact; identical to the CLI exporter output |
| `destination` | `String \| nil` | Absolute or caller-provided path when written; `nil` for inline |
| `byte_size` | `Integer` | `content.bytesize` |

**Rules**:
- Inline: the text content is the artifact; structured content carries format,
  `destination: nil`, media type, and byte size.
- Written: the text content is a one-line confirmation; structured content
  carries the destination and byte size, without duplicating the artifact.
- `output: "-"` is treated as inline (there is no separate process stdout for
  artifacts, especially in stdio mode).
- The server applies no response-size cap; inline HTML for 1,000 packages is
  roughly 2.6 MB, and clients with smaller limits must supply a destination.
- HTML title precedence: tool `report_title` > configuration `report.title` >
  exporter default.
- Writes are atomic (same-directory temporary file + rename); concurrent writes
  leave a complete artifact and the last completion wins.
- **Guarantee boundary**: only atomic replacement and last-write-wins are
  promised. Permission bits, ownership, and symbolic-link handling are not
  guaranteed and callers must not rely on them.

## 8. ErrorResult

Structured content of an `isError` tool response.

| Field | Type | Rule |
|---|---|---|
| `error.code` | `invalid_path \| invalid_request \| write_error \| internal_error` | Stable code |
| `error.message` | `String` | Actionable text that identifies the offending parameter or path and, for enum/range errors, the accepted values |
| `error.parameter` | `String \| nil` | Optional parameter name when it can be determined |

**Rules**:
- Protocol-level failures (unknown tool, malformed JSON-RPC, schema violations)
  are handled by the SDK and are not `ErrorResult`s.
- Unexpected exceptions map to `internal_error` with a generic tool message;
  details go to stderr only.
- No stack traces or source contents in tool results.

## 9. ServerSettings

| Field | Type | Default | Rule |
|---|---|---|---|
| `transport` | `:http \| :stdio` | `:http` | Selected by `--transport` |
| `host` | `String` | `127.0.0.1` | HTTP only; must be `127.0.0.1`, `localhost`, or `::1` |
| `port` | `Integer` | `9393` | HTTP only; `1..65535`; invalid/occupied fails startup |
| `working_directory` | `String` | `Dir.pwd` | Resolves relative paths and default config discovery |
| `endpoint` | `String` | `http://127.0.0.1:9393/mcp` | Displayed at startup; HTTP only |
| `concurrency_limit` | `Integer` | `8` | HTTP analyses executing concurrently; excess requests queue |
| `analysis_timeout` | `nil` | none | The server imposes no analysis timeout; clients own timeouts |
| `stderr` | `IO` | injected | Diagnostics; never stdout in stdio mode |

## 10. Server lifecycle and request transitions

```text
[configured] ──validate host/port──► [starting]
                                       │
                    HTTP: bind + Puma  │  stdio: open transport
                                       ▼
                                  [serving] ──per request──► analyze/export ──► response
                                       │
               HTTP: SIGINT/SIGTERM ───┤     stdio: EOF
                                       ▼
                                  [stopping] ──► exit 0
```

- **Startup**: validate settings, build the SDK server and tools, then start the
  selected transport. Failures exit 2 with a clear message and no stack trace.
- **Request**: schema validation (SDK) → request normalization → path/config
  validation → analysis → response. A failing request never terminates the
  server. HTTP requests beyond the 8-concurrent limit wait in the queue; none is
  rejected solely for concurrency. No server-side analysis timeout aborts work;
  a client disconnect discards the response and the analysis may finish in the
  background. stdio processes frames sequentially.
- **Shutdown**: HTTP stops accepting, drains in-flight requests without partial
  artifacts, abandons responses whose clients disconnected, and exits 0 on
  signals; stdio returns on EOF and exits 0. Stdout in stdio mode contains
  protocol frames only.

## 11. Cross-cutting invariants

- **Static analysis only**: the analyzed project is never loaded or executed.
- **Parity**: metric values and exported artifacts equal the CLI's for the same
  input/configuration (byte-identical for exports).
- **Determinism**: identical requests produce identical structured content,
  ordering, and text, with no timestamps or env-derived absolute paths.
- **Local only**: HTTP listens on loopback; non-loopback hosts are refused
  before binding; no authentication or external exposure in this wave.
- **No cache**: every call re-analyzes the current files.
- **Bounded concurrency**: at most 8 HTTP analyses execute concurrently; excess
  requests queue and complete. There is no server-side analysis timeout.
- **Destination guarantee boundary**: atomic replacement and last-write-wins
  only; permissions, ownership, and symlink behavior are not guaranteed.
- **Independence**: concurrent requests share no mutable analysis state; writes
  are atomic per request.
- **No CLI regressions**: `Analysis`, exporters, and `analyze` outputs are
  untouched; the only shared change is `Configuration.load`.
