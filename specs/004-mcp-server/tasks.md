# Tasks: MCP Server for Agent Access

**Input**: Design documents from `/specs/004-mcp-server/`
**Prerequisites**: `plan.md`, `spec.md`, `research.md`, `data-model.md`, `contracts/`, `quickstart.md`

**Tests**: Included because the project constitution (Principle IV) mandates spec-first, Red-Green-Refactor development. Each story phase lists its specs before its implementation.

**Organization**: Tasks are grouped by user story so each increment can be implemented and validated independently once the shared adapter foundation is in place.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: Which user story this task belongs to (`US1`, `US2`, `US3`, `US4`)
- Include exact file paths in descriptions

## Path Conventions

Single Ruby gem: library code under `lib/package_metrics/`, specs under `spec/`, executable under `bin/`.

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Dependencies, CLI wiring, configuration reuse, and test helpers.

- [X] T001 Add `mcp`, `rack`, and `puma` runtime constraints to `package-metrics.gemspec` and `faraday` to the `:development, :test` group in `Gemfile`; refresh `Gemfile.lock` with `bundle install`
- [X] T002 [P] Write the failing CLI help spec in `spec/package_metrics/cli_spec.rb` first, then add the lazy `mcp` command dispatch and usage line to `lib/package_metrics/cli.rb`; the spec asserts `--help` lists `package-metrics mcp`
- [X] T003 [P] Write the failing configuration specs in `spec/package_metrics/configuration_spec.rb` first, then add `Configuration.load(path: nil, working_directory: Dir.pwd)` to `lib/package_metrics/configuration.rb`; cover explicit file, default `.package_metrics.yml` discovery, and missing-file behavior
- [X] T004 [P] Create `lib/package_metrics/mcp.rb` with the `PackageMetrics::Mcp` namespace and `require "mcp"`, ready for adapter requires added by later tasks
- [X] T005 [P] Add `spec/support/mcp_server_helpers.rb` with free-port allocation, subprocess spawn/readiness/termination, temporary project helpers, and official `MCP::Client` helpers used by integration specs
- [X] T006 [P] Extend `spec/package_metrics/gemspec_spec.rb` to assert the new runtime dependencies and that `lib/package_metrics/mcp/**/*.rb` is packaged in the gem

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Adapter plumbing shared by every story — options, validation, requests, responses, SDK server, and both transports.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete.

- [X] T007 Write the failing command specs in `spec/package_metrics/mcp/command_spec.rb` first, then implement option parsing and a settings value object in `lib/package_metrics/mcp/command.rb`; cover defaults, `--transport`/`--host`/`--port`, loopback-only hosts, invalid port/transport, stdio-only rules, and `--help`
- [X] T008 [P] Write the failing path-validator specs (missing/non-`.rb`, `empty_scope` rejection, valid directories) in `spec/package_metrics/mcp/path_validator_spec.rb` first, then implement `lib/package_metrics/mcp/path_validator.rb` (FR-027)
- [X] T009 Write the failing request specs in `spec/package_metrics/mcp/request_spec.rb` first, then implement `lib/package_metrics/mcp/request.rb` to normalize tool arguments, build the effective configuration through `Configuration.load` + `with_overrides`, and validate grouping/thresholds/fail gate/format/output/report title
- [X] T010 [P] Write the failing response specs in `spec/package_metrics/mcp/response_spec.rb` first, then implement `lib/package_metrics/mcp/response.rb` with builders for analysis success, inline export, written export, and `isError` results with structured `error` codes
- [X] T011 [P] Write the failing server specs in `spec/package_metrics/mcp/server_spec.rb` first, then implement `lib/package_metrics/mcp/server.rb` to build `MCP::Server` with name/title/version/instructions, accept tool registrations, and expose a build method used by the command
- [X] T012 [P] Write the failing stdio-runner specs in `spec/package_metrics/mcp/stdio_runner_spec.rb` first, then implement `lib/package_metrics/mcp/stdio_runner.rb` around `MCP::Server::Transports::StdioTransport` with an injectable transport factory; cover EOF return and stderr-only diagnostics
- [X] T013 [P] Write the failing HTTP-app specs in `spec/package_metrics/mcp/http_app_spec.rb` first, then implement `lib/package_metrics/mcp/http_app.rb` to delegate `/mcp` to the Streamable HTTP transport and return `404` elsewhere
- [X] T014 Write the failing HTTP-runner specs in `spec/package_metrics/mcp/http_runner_spec.rb` first, then implement `lib/package_metrics/mcp/http_runner.rb` with loopback validation, bind pre-flight, an injectable Puma launcher, and `/mcp` serving; thread-pool, timeout, and signal details are completed in T042; cover startup/bind errors
- [X] T015 Write the failing dispatch specs in `spec/package_metrics/mcp/command_spec.rb` first, then wire `Mcp::Command` to `StdioRunner`/`HttpRunner` and add the adapter requires to `lib/package_metrics/mcp.rb`; cover transport selection and exit codes

**Checkpoint**: The server can start over HTTP or stdio with no tools; user stories can begin.

---

## Phase 3: User Story 1 — Analyze a project from an AI agent (Priority: P1) 🎯 MVP

**Goal**: Expose `analyze_project` over both transports, returning the full schema-1.0 payload plus text and `mcp.warnings`/`mcp.gate`.

**Independent Test**: Start the server on loopback HTTP (or via the stdio client), discover `analyze_project`, analyze `spec/fixtures/projects/clean_layers/lib`, and confirm the structured metrics and text match the CLI for the same input.

### Tests for User Story 1

> Write these tests first and confirm they fail before implementing.

- [X] T016 [P] [US1] Unit spec for the gate outcome (configured/not, threshold, violated, package names in ranking order) in `spec/package_metrics/mcp/gate_spec.rb`
- [X] T017 [P] [US1] Unit spec for text composition (summary, warnings section, gate line, determinism) in `spec/package_metrics/mcp/text_report_spec.rb`
- [X] T018 [P] [US1] Tool spec for `analyze_project` (name, description, schema, required paths, enums, defaults, `additionalProperties: false`, delegation) in `spec/package_metrics/mcp/tools/analysis_spec.rb`
- [X] T019 [P] [US1] Service spec for the analysis path (success, zero-package success when Ruby files are fully excluded, `PathError`/`ConfigurationError` mapping with the minimum message contract, unexpected error, no stack trace) in `spec/package_metrics/mcp/service_spec.rb`
- [X] T020 [P] [US1] HTTP integration spec using `MCP::Client::HTTP` for the happy path and raw HTTP requests for protocol errors (initialize, tools/list, analyze_project payload parity, invalid path error, malformed JSON-RPC, unknown tool, unsupported protocol version, server stays available) in `spec/integration/mcp_http_spec.rb`
- [X] T021 [P] [US1] Stdio integration spec using `MCP::Client::Stdio` for the happy path and raw newline-delimited frames for protocol errors (discovery, analyze_project payload parity, invalid path error, malformed frame, unknown tool, unsupported protocol version, server stays available) in `spec/integration/mcp_stdio_spec.rb`

### Implementation for User Story 1

- [X] T022 [P] [US1] Implement `lib/package_metrics/mcp/gate.rb` with the structured gate outcome used by the analysis envelope
- [X] T023 [P] [US1] Implement `lib/package_metrics/mcp/text_report.rb` composing `Report::Summary` with warnings and gate text
- [X] T024 [US1] Implement `lib/package_metrics/mcp/tools/analysis.rb` with the advertised name, description, JSON Schema, and call delegation
- [X] T025 [US1] Implement `lib/package_metrics/mcp/service.rb` analysis flow: build request, validate paths, run `PackageMetrics.analyze`, build the `Payload` + `mcp` envelope, and map errors
- [X] T026 [US1] Register `Tools::Analysis` in `Mcp::Server` and require the new files from `lib/package_metrics/mcp.rb`
- [X] T027 [US1] Run `bundle exec rspec spec/package_metrics/mcp spec/integration/mcp_http_spec.rb spec/integration/mcp_stdio_spec.rb`; fix US1 parity, ordering, and error-message failures

**Checkpoint**: US1 is a complete MVP over both transports.

---

## Phase 4: User Story 2 — Produce shareable reports and exports (Priority: P2)

**Goal**: Expose `export_report` for summary/JSON/CSV/HTML, inline or atomically written, byte-identical to the CLI.

**Independent Test**: Call `export_report` for each format over both transports, compare bytes with the CLI exporters for the same input/configuration, and verify inline versus written behavior.

### Tests for User Story 2

- [ ] T028 [P] [US2] Unit spec for atomic destination writes (replace, parent directories, last-write-wins, unwritable path, no permission/symlink assertions) in `spec/package_metrics/mcp/destination_writer_spec.rb`
- [ ] T029 [P] [US2] Tool spec for `export_report` (format required, output/report_title, schema, delegation) in `spec/package_metrics/mcp/tools/export_spec.rb`
- [ ] T030 [P] [US2] Extend `spec/package_metrics/mcp/service_spec.rb` for export: inline content for all four formats, written destination, byte size, HTML title precedence, write errors, and a representative large inline HTML plus the written fallback
- [ ] T031 [P] [US2] Parity integration spec comparing tool payloads/artifacts with `Summary`, `JsonExporter`, `CsvExporter`, and `HtmlExporter` across fixtures, including a no-external-URL assertion for HTML, in `spec/integration/mcp_parity_spec.rb`

### Implementation for User Story 2

- [ ] T032 [P] [US2] Implement `lib/package_metrics/mcp/destination_writer.rb` with same-directory temporary write + rename, parent creation, last-write-wins, and `cannot write` errors
- [ ] T033 [US2] Implement `lib/package_metrics/mcp/tools/export.rb` with the advertised name, description, JSON Schema, and call delegation
- [ ] T034 [US2] Add export flow to `lib/package_metrics/mcp/service.rb`: render the requested format, return inline content or write atomically, apply report title precedence, and report byte size
- [ ] T035 [US2] Register `Tools::Export` in `Mcp::Server` and require the new files from `lib/package_metrics/mcp.rb`
- [ ] T036 [US2] Run `bundle exec rspec spec/package_metrics/mcp/destination_writer_spec.rb spec/package_metrics/mcp/tools/export_spec.rb spec/package_metrics/mcp/service_spec.rb spec/integration/mcp_parity_spec.rb`; fix byte-parity and title-precedence failures

**Checkpoint**: US1 and US2 work independently over both transports.

---

## Phase 5: User Story 4 — Run and operate the server safely (Priority: P2)

**Goal**: Loopback-only HTTP, Host/Origin rejection, fixed 8-concurrent queueing, no server timeout, explicit logging, and clean shutdown.

**Independent Test**: Default HTTP accepts loopback only and refuses non-loopback hosts; browser origins receive 403; 20 submitted requests complete while queued; logs show startup and per-call outcomes without source contents; signals and stdio EOF exit 0.

### Tests for User Story 4

- [ ] T037 [P] [US4] Extend `spec/package_metrics/mcp/command_spec.rb` for non-loopback rejection, `--host`/`--port` with stdio, invalid transport/port, help exit 0, and errors without stack traces
- [ ] T038 [P] [US4] HTTP security integration spec for non-loopback startup refusal, unexpected `Origin` 403, absent `Origin` accepted, non-loopback `Host` 403, `/other` 404, port-in-use exit 2, and 100 consecutive invalid requests without restart in `spec/integration/mcp_security_spec.rb`
- [ ] T039 [P] [US4] Concurrency integration spec submitting 20 requests at once, verifying queueing with the 8-concurrent limit, no server timeout, and uncontaminated results in `spec/integration/mcp_concurrency_spec.rb`
- [ ] T040 [P] [US4] Shutdown/stdout-purity integration spec for `SIGTERM`/`SIGINT` exit 0 with in-flight requests completing without partial artifacts, disconnected responses abandoned, stdio EOF exit 0, and protocol-only stdout in `spec/integration/mcp_shutdown_spec.rb`
- [ ] T041 [P] [US4] Logging integration spec for the HTTP startup endpoint, one outcome line per tool call, stderr diagnostics in stdio, and zero source contents in logs in `spec/integration/mcp_logging_spec.rb`

### Implementation for User Story 4

- [ ] T042 [US4] Configure `lib/package_metrics/mcp/http_runner.rb` with the fixed 8-thread pool, no analysis timeout, bind-error mapping, and graceful signal handling that drains in-flight requests, abandons disconnected responses, and exits 0; cover these cases in `spec/package_metrics/mcp/http_runner_spec.rb`
- [ ] T043 [US4] Add startup and per-call outcome logging to `lib/package_metrics/mcp/server.rb`, `lib/package_metrics/mcp/service.rb`, and the runners using stderr only
- [ ] T044 [US4] Wire the SDK `exception_reporter` to stderr in `lib/package_metrics/mcp/server.rb`; ensure tool results never contain stack traces
- [ ] T045 [US4] Add end-to-end command exit-code coverage for non-loopback hosts, invalid ports/transports, and stdio host/port combinations in `spec/integration/mcp_security_spec.rb`; adjust `lib/package_metrics/mcp/command.rb` only for contract gaps found by that integration test
- [ ] T046 [US4] Run `bundle exec rspec spec/package_metrics/mcp/command_spec.rb spec/integration/mcp_security_spec.rb spec/integration/mcp_concurrency_spec.rb spec/integration/mcp_shutdown_spec.rb spec/integration/mcp_logging_spec.rb`; fix security, queueing, logging, and shutdown failures

**Checkpoint**: The server is safe and operable on the local machine.

---

## Phase 6: User Story 3 — Honor project configuration and quality gates (Priority: P3)

**Goal**: Match CLI configuration precedence and warnings, and return threshold statuses plus the gate outcome as structured data.

**Independent Test**: Run the CLI and the server against the same config file, thresholds, and gate; confirm identical effective settings, warnings, threshold statuses, and gate outcomes.

### Tests for User Story 3

- [ ] T047 [P] [US3] Extend `spec/package_metrics/mcp/request_spec.rb` for config-file precedence, additive excludes, grouping/threshold overrides, tool-supplied `fail_above_distance` setting `thresholds.distance`, invalid config errors, and warnings
- [ ] T048 [P] [US3] Extend `spec/package_metrics/mcp/gate_spec.rb` for a config-file `fail_above_distance`, violated-package ordering, and threshold statuses
- [ ] T049 [P] [US3] Configuration integration spec over HTTP and stdio for effective settings, warnings surfaced in results, gate outcomes, CLI parity, and invalid config leaving the server alive in `spec/integration/mcp_configuration_spec.rb`

### Implementation for User Story 3

- [ ] T050 [US3] Write the failing all-excluded specs first, then add a fixture/configuration with valid Ruby files removed by globs and cover the FR-012 success-with-zero-packages path in `spec/package_metrics/mcp/service_spec.rb` and `spec/integration/mcp_configuration_spec.rb`
- [ ] T051 [US3] Add `mcp.warnings` and `mcp.gate` to the analysis envelope and text in `lib/package_metrics/mcp/response.rb`, `lib/package_metrics/mcp/service.rb`, and `lib/package_metrics/mcp/text_report.rb`
- [ ] T052 [US3] Align `fail_above_distance`/threshold semantics and threshold statuses with the CLI in `lib/package_metrics/mcp/gate.rb` and `lib/package_metrics/mcp/service.rb`; run the US3 specs and fix parity failures

**Checkpoint**: Configuration and gate behavior match the CLI.

---

## Phase 7: Polish & Cross-Cutting Concerns

**Purpose**: Documentation, measurement, CI/Docker parity, and final verification.

- [ ] T053 [P] Update `README.md` with MCP usage (HTTP/stdio), tool reference, client configuration, local-only security posture, concurrency/timeout policy, destination guarantee boundary, limitations, and roadmap
- [ ] T054 [P] Add the MCP adapter stage to `spec/benchmarks/analysis_benchmark.rb` and record the measured overhead and server end-to-end time in `README.md`
- [ ] T055 [P] Update `.github/workflows/ci.yml` (and Docker Compose docs) to run the MCP suite, `bundle exec bin/package-metrics mcp --help`, and the existing example analysis
- [ ] T056 Run the full gates: `bundle exec rspec`, `bundle exec rubocop`, `docker compose run --rm app bundle exec rspec`, and `docker compose run --rm app bundle exec rubocop`; fix all failures
- [ ] T057 Validate `specs/004-mcp-server/quickstart.md` end to end (HTTP, stdio, Docker host networking, SC-001–SC-014) and record any deviations
- [ ] T058 Audit determinism, parity, loopback-only behavior, Origin/Host rejection, SC-010 (no analyzed code executed, no network references in HTML), logging (no source contents), and atomic export writes across `lib/package_metrics/mcp/`; fix gaps
- [ ] T059 Verify 100% line coverage over `lib/package_metrics/mcp/` with `COVERAGE=true bundle exec rspec`, remove dead code, and confirm RuboCop reports no offenses

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: T001 first (dependencies); T002–T006 can follow in parallel.
- **Foundational (Phase 2)**: Depends on Setup. T007, T008, T010, T011, T012, T013 can run in parallel; T009 depends on T003/T008; T014 depends on T013; T015 depends on T007/T012/T014. **Blocks all stories.**
- **User Stories (Phases 3–6)**: Depend on Foundational. US1 is the MVP and establishes the analysis service. US2 and US3 extend the same service/server files, so run them after US1 unless coordinated. US4 hardens the runners and can run after Foundational, but its tests exercise US1's tool, so run it after or alongside US1.
- **Polish (Phase 7)**: Depends on the desired user stories.

### User Story Dependencies

- **US1 (P1)**: No story dependencies after Foundational; establishes `Service#analyze`, `Gate`, `TextReport`, and the analysis tool.
- **US2 (P2)**: Depends on US1's `Service`/`Server`/tool registration; adds export without changing analysis.
- **US4 (P2)**: Depends on Foundational runners and US1's analysis tool for end-to-end security/concurrency/shutdown tests.
- **US3 (P3)**: Depends on US1's `Request`/`Service`/response envelope; adds configuration warnings, gate structured data, and CLI parity.

### Parallel Opportunities

- Setup: T002, T003, T004, T005, T006 (T001 first).
- Foundational: T007, T008, T010, T011, T012, T013 in parallel.
- US1: tests T016–T021 in parallel; implementations T022/T023 in parallel; T024–T026 follow.
- US2: tests T028–T031 in parallel; T032 in parallel; T033–T035 follow.
- US4: tests T037–T041 in parallel; T042 can run in parallel; T045 follows T038 (same security spec); T043/T044 coordinate on `server.rb`/`service.rb`.
- US3: tests T047–T049 in parallel; T050–T052 follow.
- Polish: T053–T055 in parallel; T056–T059 sequential.

---

## Parallel Example: User Story 1

```bash
# Write the failing specs together:
rspec spec/package_metrics/mcp/gate_spec.rb
rspec spec/package_metrics/mcp/text_report_spec.rb
rspec spec/package_metrics/mcp/tools/analysis_spec.rb
rspec spec/package_metrics/mcp/service_spec.rb
rspec spec/integration/mcp_http_spec.rb
rspec spec/integration/mcp_stdio_spec.rb

# Then implement the independent pieces:
# T022 lib/package_metrics/mcp/gate.rb
# T023 lib/package_metrics/mcp/text_report.rb
# followed by T024–T026
```

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Setup and Foundational.
2. Implement US1: gate, text report, analysis tool, service, registration.
3. Stop and validate with both transports against `clean_layers`.
4. Demo the analyze tool before adding exports.

### Incremental Delivery

1. Setup + Foundational → server starts.
2. US1 → analysis via agents (MVP).
3. US2 → exports and parity.
4. US4 → safe operation, concurrency, logging, shutdown.
5. US3 → configuration and gate parity.
6. Polish → README, benchmark, CI/Docker, full gates.

## Notes

- [P] tasks touch different files and have no incomplete dependencies.
- Tests are written first and must fail before implementation (Constitution Principle IV).
- Each story ends with a checkpoint that can be validated independently.
- Keep commits atomic and Conventional Commits; update the README for public behavior changes.
- Do not run `gem push`, `rake release`, or force-push for this feature.
