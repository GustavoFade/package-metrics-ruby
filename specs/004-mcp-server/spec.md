# Feature Specification: MCP Server for Agent Access

**Feature Branch**: `004-mcp-server`
**Created**: 2026-12-15
**Status**: Draft
**Input**: User description: "Add MCP support (create an MCP server) at https://ruby.sdk.modelcontextprotocol.io/ so agents can use it; the transport will be HTTP. As tools, the server will offer what the CLI does, adapted for use by agents."

## Clarifications

### Session 2026-12-15

- Q: Should the MCP server restrict which filesystem paths an agent may ask it to analyze? → A: No; the server does exactly what the CLI does today with the parameters passed to the tool. The only upfront guard is validating that every supplied path exists and is a Ruby target (a directory or a `.rb` file). The AI agent only invokes the tool; the server performs the analysis.
- Q: How should two concurrent exports targeting the same destination be handled? → A: Each request writes atomically (temporary file plus rename); when they finish concurrently, the last completed write wins, with no partial or corrupted artifact.
- Q: Should a valid directory that contains no Ruby files be rejected by the initial validation or treated as an empty successful scope? → A: Rejected when none of the supplied paths contains any Ruby file (checked before exclusions); if Ruby files exist but exclusions or grouping leave the effective scope empty, the CLI's zero-package success is preserved.
- Q: What does "twenty simultaneous requests" mean in SC-004? → A: Twenty requests submitted concurrently, without waiting for earlier responses; some may execute in parallel and some may wait for capacity, and all must complete with correct results.
- Q: How should long-running analyses and excess concurrent requests be handled? → A: HTTP concurrency is bounded at a documented fixed limit (8 in this wave) and excess requests wait and complete; the server imposes no analysis timeout and clients own their timeouts. Configurable limits, cancellation, and admission control are deferred.
- Q: What guarantees apply to an export destination? → A: Only atomic replacement and last-write-wins; permission bits, ownership, and symbolic-link handling are explicitly not guaranteed.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Analyze a project from an AI agent (Priority: P1)

As an AI agent working inside a developer's editor, I want to connect to a
PackageMetrics server — over HTTP or through a process the client launches — and
ask it to analyze one or more source paths, so I can report coupling and
abstraction problems and propose refactorings without shell access, custom
scripts, or knowledge of the tool's internals.

**Why this priority**: it is the reason the feature exists. The analysis engine
already produces the complete dataset behind the CLI; exposing it as a
discoverable tool turns that engine into a capability agents can use
conversationally. Every other story builds on this one.

**Independent Test**: start the server on the default loopback endpoint, connect
with any MCP-compatible client, discover the analysis tool, invoke it against
the example project, and confirm the returned package metrics, overview,
metadata, and skipped files match the CLI output for the same input and
configuration.

**Acceptance Scenarios**:

1. **Given** a running server and a connected MCP client, **When** the agent
   lists the server's capabilities, **Then** an analysis tool is discoverable
   with a description and an input schema that names every required and optional
   parameter, its type, and its default.
2. **Given** one or more source paths, **When** the agent invokes the analysis
   tool, **Then** the result contains every analyzed package with its name,
   afferent coupling, efferent coupling, abstractness, instability, distance,
   zone, dependencies, and dependents, plus the overview, the effective analysis
   metadata, and the skipped files with their reasons.
3. **Given** the same paths and configuration, **When** the analysis is invoked
   twice, **Then** both results are identical in content and ordering, with no
   timestamps or environment-derived values.
4. **Given** files that cannot be parsed, **Then** they are reported as skipped
   with a stable reason and the analysis still completes successfully.
5. **Given** supplied paths that contain Ruby files but whose effective scope is
   empty after exclusions or grouping, **Then** the tool succeeds and states
   explicitly that zero packages were analyzed.
6. **Given** the server is running, **When** an agent supplies no paths,
   **Then** the tool returns an actionable validation error and the server keeps
   serving other requests.
7. **Given** a path that does not exist or is a file without the `.rb` extension,
   **or** a request in which none of the supplied directories contains any Ruby
   file, **When** the agent invokes the analysis tool, **Then** the tool rejects
   the request before analyzing anything, identifies the offending input, and
   the server keeps serving other requests.

---

### User Story 2 - Produce shareable reports and exports (Priority: P2)

As an AI agent, I want to ask the server to render the analysis as a terminal
summary, JSON, CSV, or self-contained HTML report, receiving the content
directly or having it written to a destination, so I can hand the developer an
artifact that matches what the command line would produce.

**Why this priority**: it completes the agent-facing surface with the CLI's
output formats and enables the agent to deliver the visible product (the HTML
report) without taking over the developer's terminal.

**Independent Test**: invoke the export tool for each supported format against
the example project, compare the content with the CLI-generated artifact for the
same input and configuration, and confirm that supplying a destination writes
the file while omitting it returns the content in the tool result.

**Acceptance Scenarios**:

1. **Given** an analysis request and a supported format, **When** the export
   tool is invoked without a destination, **Then** the rendered artifact is
   returned in the tool result.
2. **Given** a destination, **When** the export tool is invoked, **Then** the
   artifact is written there and the result confirms the destination that was
   written.
3. **Given** the same input and configuration, **Then** every exported format is
   identical to the corresponding CLI output, including the self-contained HTML
   report with embedded assets and escaped dynamic values.
4. **Given** a destination that cannot be written, **Then** the tool returns an
   actionable error and the server keeps serving other requests.
5. **Given** an HTML export, **Then** the artifact still opens from the
   filesystem with no network access and remains byte-identical for identical
   input.
6. **Given** two exports targeting the same destination, **When** they complete,
   **Then** the destination always contains a complete artifact from one
   request, never a partial file, and the last completed write wins.

---

### User Story 3 - Honor project configuration and quality gates (Priority: P3)

As an agent, I want the analysis to use the project's configuration file,
grouping, exclusions, thresholds, and distance gate exactly as the CLI does, so
my recommendations stay consistent with the developer's CI instead of relying on
defaults I guessed.

**Why this priority**: configuration consistency is what makes agent advice
trustworthy in a real project, but the core analysis and exports are already
useful without it.

**Independent Test**: run the CLI and the server against the same project and
configuration, including thresholds and the distance gate, and confirm identical
effective settings, threshold statuses, and gate outcomes.

**Acceptance Scenarios**:

1. **Given** a configuration file discovered at the default location or supplied
   explicitly, **When** the agent invokes a tool, **Then** the effective paths,
   grouping, exclusions, thresholds, and report settings follow the same
   precedence as the CLI: tool parameters override the file, which overrides
   defaults.
2. **Given** unknown keys or recoverable issues in the configuration file,
   **Then** the result preserves the CLI's warning behavior and surfaces the
   warnings to the agent instead of silently discarding them.
3. **Given** a distance gate, **Then** the result reports whether the gate was
   violated and which packages exceeded it as structured data, without relying
   on process exit codes.
4. **Given** threshold settings without a gate, **Then** the result includes the
   threshold statuses for each package and never turns a threshold exceedance
   into an error.
5. **Given** an invalid configuration file, grouping, threshold, or distance,
   **Then** the tool returns an actionable error and the server keeps serving.

---

### User Story 4 - Run and operate the server safely (Priority: P2)

As a developer, I want the server to run on my own machine with safe defaults —
HTTP limited to loopback and a standard-input/output mode for clients that
launch the process — and to shut down cleanly, so making my project analyzable
by an agent does not expose my filesystem to other machines.

**Why this priority**: the server reads source code from arbitrary paths on the
host. Safe defaults are a precondition for recommending the feature, and they
are independent of the analysis and export stories.

**Independent Test**: start HTTP mode with no options and confirm only loopback
accepts connections; attempt a non-loopback bind and confirm it is refused; run
the standard-input/output mode with an MCP client that launches the process and
confirm the protocol flows on standard output while diagnostics stay on
standard error; stop each mode and confirm a clean exit.

**Acceptance Scenarios**:

1. **Given** no server options, **When** HTTP mode starts, **Then** it listens
   only on the loopback interface on a documented default port and prints the
   endpoint it is serving.
2. **Given** the standard-input/output mode, **Then** protocol messages flow
   over standard input and standard output, diagnostics and logs go to standard
   error only, and the process exits cleanly when its input closes.
3. **Given** an explicit HTTP host and port, **Then** the server uses them, and
   binding to any non-loopback interface is refused with an explanatory message
   because external exposure is out of scope for this wave.
4. **Given** an HTTP request carrying an unexpected browser origin, **Then** the
   server rejects it to prevent cross-origin and DNS-rebinding access.
5. **Given** a port already in use, an invalid host, or an invalid transport
   selection, **Then** startup fails with a clear message and a non-zero exit
   status, without a stack trace.
6. **Given** a running HTTP server, **When** it receives an interrupt or
   termination signal, **Then** it stops accepting new requests, allows
   in-flight requests to complete without partial artifacts, abandons requests
   whose clients have disconnected (discarding their responses), and exits with
   a success status.
7. **Given** concurrent HTTP requests, **Then** each is analyzed independently
   with no shared mutable state and no cross-contamination of results.
8. **Given** more concurrent HTTP requests than the documented concurrency
   limit, **Then** excess requests wait and complete, none is rejected solely
   for concurrency, and no server-imposed analysis timeout aborts the work.
9. **Given** a running server in either transport, **When** tools are called,
   **Then** the HTTP endpoint is logged at startup and each call's outcome is
   logged to the operator console (stderr in the standard-input/output mode),
   and no log line contains analyzed source contents.

---

### Edge Cases

- A path does not exist or is not readable: the tool returns an actionable error
  identifying the path, and the server remains available.
- The path list is empty: validation error, not a zero-package success.
- A path exists but is not a Ruby source target (for example, a file whose
  extension is not `.rb`): rejected before analysis with an actionable error
  identifying the path.
- None of the supplied paths contains any Ruby file: rejected before analysis
  with an actionable error stating that the input is not Ruby.
- Ruby files exist in the supplied paths, but exclusions or grouping leave the
  effective scope empty: success with an explicit zero-package statement,
  matching the CLI's empty-scope behavior.
- Grouping, format, threshold, distance, or report title values are invalid:
  validation error identifying the offending value and the accepted values.
- The configuration file is missing, invalid, or contains unknown keys: same
  outcome as the CLI, with warnings surfaced in the tool result.
- A malformed protocol request, an unknown tool name, or an unsupported protocol
  version: protocol-level error that does not crash the server.
- A client disconnects while an analysis is running: the response is discarded,
  the analysis may finish in the background, and subsequent requests are
  unaffected.
- An analysis exceeds the client's timeout: the server does not abort it with a
  server-imposed timeout; the client may stop waiting, and other requests are
  unaffected.
- More concurrent HTTP requests arrive than the documented concurrency limit:
  excess requests wait and complete, and none is rejected solely for
  concurrency.
- The standard-input/output mode reaches end of input while a request is being
  processed: the server finishes or abandons the work predictably and exits
  without writing non-protocol data to standard output.
- Two or more HTTP analyses run concurrently on the same paths: each result is
  complete, deterministic, and unaffected by the other.
- An export destination is a directory, a read-only location, or otherwise
  unwritable: actionable error, no partial artifact promised, server remains up.
- Two exports target the same destination concurrently: each write is atomic,
  the last completion wins, and the destination never holds a partial artifact.
- A destination has restrictive permissions or is a symbolic link: permission
  bits, ownership, and symbolic-link handling are not guaranteed; only atomic
  replacement and last-write-wins apply.
- An HTML export is requested without a destination: the content is returned
  inline with no server-side size cap (the report for 1,000 packages is roughly
  2.6 MB); callers that cannot accept large payloads supply a destination
  instead.
- Package names, file paths, or skip messages contain special or non-ASCII
  characters: they are preserved literally and escaped in the HTML output.
- A distance gate is violated: the analysis succeeds and reports the violation
  as data; it is not a tool error.
- A non-loopback HTTP host is requested: startup is refused with an explanatory
  message; external exposure is deferred to the roadmap.
- An invalid transport selection is requested: startup fails with an explanatory
  message listing the supported transports.
- The same analysis is requested repeatedly: every call reflects the current
  files on disk, with no cross-call caching.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The product MUST provide a long-running server that speaks the
  Model Context Protocol over two transports — HTTP and standard
  input/output — supporting the initialization, capability/tool discovery, and
  tool invocation exchanges expected by MCP-compatible clients.
- **FR-002**: The operator MUST be able to start the server through the product's
  command-line entry point and select the transport. HTTP mode MUST accept a
  host and port, defaulting to loopback on a documented default port. The
  standard-input/output mode MUST use the process's standard streams and need no
  port.
- **FR-003**: Every tool MUST be discoverable from the protocol alone: each MUST
  declare a name, a description of what it does and when to use it, and an input
  schema naming required and optional parameters, their types, defaults, and
  accepted values.
- **FR-004**: An analysis tool MUST accept one or more source paths plus the same
  analysis settings the CLI accepts: grouping level, exclusion patterns,
  configuration file, distance/afferent/efferent thresholds, and the distance
  gate.
- **FR-005**: The analysis result MUST include, for every package, its name,
  afferent coupling, efferent coupling, abstractness, instability, distance,
  zone, dependencies, and dependents; plus the overview, the effective analysis
  metadata (paths, grouping, exclusions, thresholds, tool version), the skipped
  files with their reasons, any configuration warnings, the per-package
  threshold statuses, and the gate outcome.
- **FR-006**: Tool results MUST be deterministic: the same input and
  configuration MUST produce identical content and ordering, with no timestamps
  or environment-derived absolute paths beyond the paths supplied by the caller.
- **FR-007**: The server MUST use the existing static analysis: analyzed code
  MUST NOT be loaded or executed, and metric values MUST be identical to the
  CLI's for the same input and configuration.
- **FR-008**: An export tool MUST render the same analysis as a terminal
  summary, JSON, CSV, or self-contained HTML report, accepting the report title
  for HTML and the same analysis settings as the analysis tool.
- **FR-009**: When no destination is supplied, the export tool MUST return the
  rendered artifact in the tool result; when a destination is supplied, it MUST
  write the artifact there and confirm the destination in the result, without
  repeating the full content.
- **FR-010**: Exported artifacts MUST be identical to the CLI's output for the
  same input and configuration, including the HTML report's self-containment,
  escaping, and zero network requests at view time.
- **FR-011**: A destination that cannot be written MUST produce an actionable
  error result and MUST NOT terminate the server.
- **FR-012**: When Ruby files exist in the supplied paths but exclusions or
  grouping leave the analyzed scope empty, the analysis MUST succeed and
  explicitly state that zero packages were analyzed, matching the CLI's
  behavior. A request in which no supplied path contains any Ruby file is
  rejected per FR-027.
- **FR-013**: Invalid tool parameters MUST produce an error result that
  identifies the offending parameter and the accepted values, without a stack
  trace, and MUST NOT terminate the server.
- **FR-014**: Malformed protocol requests, unknown tool names, and unsupported
  protocol versions MUST produce protocol-level errors and MUST NOT terminate
  the server.
- **FR-015**: The server MUST process concurrent requests independently, with no
  shared mutable analysis state and no cross-contamination of results.
- **FR-016**: Configuration precedence MUST match the CLI (tool parameters over
  configuration file over defaults), discover the default configuration file
  relative to the server's working directory, and surface configuration warnings
  in the tool result instead of only on an operator console.
- **FR-017**: The distance gate MUST be reported as structured data (violated or
  not, and which packages exceeded the threshold) rather than as a process exit
  code; threshold exceedances without a gate MUST NOT be errors.
- **FR-018**: In HTTP mode the server MUST listen only on loopback in this wave,
  MUST refuse any non-loopback host with an explanatory message, and MUST NOT
  provide authentication or external-access options; external exposure is
  explicitly deferred to the roadmap.
- **FR-019**: In HTTP mode the server MUST reject requests carrying an unexpected
  browser origin, mitigating cross-origin and DNS-rebinding access.
- **FR-020**: Startup failures (port in use, invalid host, invalid transport,
  unsupported transport) MUST produce a clear message and a non-zero exit status
  without a stack trace.
- **FR-021**: Interrupt and termination signals in HTTP mode, and end of input in
  the standard-input/output mode, MUST trigger a clean shutdown: stop accepting
  new work, allow in-flight requests to complete without partial artifacts,
  abandon requests whose clients already disconnected (discarding their
  responses), and exit with a success status.
- **FR-022**: The server MUST log its endpoint at startup (HTTP mode) and the
  outcome of each request to the operator console, without logging analyzed
  source contents or secrets. In the standard-input/output mode, standard output
  is reserved exclusively for protocol messages and all diagnostics MUST go to
  standard error.
- **FR-023**: Tool results MUST expose both machine-readable structured content
  and human-readable text, and failures MUST be identifiable as error results by
  the client.
- **FR-024**: The feature MUST NOT change metric definitions, parser behavior,
  graph construction, report content, or the existing CLI behavior; the server
  is an additional edge adapter over the existing analysis capability.
- **FR-025**: The README MUST document how to start the server in both modes, how
  to configure a common MCP client for each transport, the tool reference with
  parameters and outputs, the local-only security posture and its roadmap, and
  the known limitations.
- **FR-026**: In the standard-input/output mode the server MUST correlate each
  response with its request, MUST keep protocol framing intact, and MUST NOT
  terminate because of a single malformed or failed request while input remains
  open.
- **FR-027**: Before any analysis, the server MUST validate every supplied path:
  each MUST exist and MUST be either a directory or a file with the `.rb`
  extension. Missing paths and non-Ruby targets MUST be rejected with an
  actionable error identifying the path, and no analysis MUST run. If none of
  the supplied paths contains any Ruby file (checked before applying
  exclusions), the request MUST be rejected as not Ruby. If Ruby files exist but
  exclusions or grouping leave the effective scope empty, the analysis MUST
  succeed and state that zero packages were analyzed, matching the CLI.
- **FR-028**: Concurrent exports targeting the same destination MUST each write
  atomically, so that the destination always holds a complete artifact — either
  the previous one or the newly finished one — and never a partial file. When
  writes overlap, the last completed write wins. Only the destination guarantees
  in FR-030 apply.
- **FR-029**: In HTTP mode the server MUST bound concurrent analyses at a
  documented fixed limit (8 in this wave) and MUST queue requests beyond that
  limit rather than rejecting them solely for concurrency. The server MUST NOT
  impose an analysis timeout; clients are responsible for their own timeouts.
  Configurable limits, request cancellation, and configurable admission control
  are out of scope for this wave.
- **FR-030**: Export destination guarantees MUST be limited to atomic
  replacement and last-write-wins (FR-028). The contract MUST NOT promise
  permission bits, ownership, or symbolic-link behavior for exported files, and
  callers MUST NOT rely on them.

### Key Entities

- **Tool definition**: a named capability exposed to agents, with a description
  and an input schema that documents every required and optional parameter,
  default, and accepted value.
- **Analysis request**: the paths to analyze plus the grouping, exclusions,
  configuration file, thresholds, and distance-gate settings supplied by the
  caller.
- **Analysis result**: the immutable payload shared with the CLI outputs —
  packages and their five metrics, zones, dependencies, and dependents;
  overview; effective metadata; skipped files; warnings; threshold statuses; and
  gate outcome.
- **Export request**: the analysis request plus an output format, an optional
  destination, and an optional report title.
- **Export artifact**: the rendered summary, JSON, CSV, or HTML document,
  returned inline or written to the destination, with its size and location when
  written. Only atomic replacement and last-write-wins are guaranteed;
  permissions, ownership, and symbolic-link behavior are not.
- **Error result**: an actionable description of what was wrong, which parameter
  or path caused it, and what the caller can do, distinguishable from a
  successful result.
- **Server settings**: transport (HTTP or standard input/output), host and port
  when HTTP applies, the working directory that determines how the server
  communicates and resolves relative paths, and the fixed HTTP concurrency limit
  (8) with queueing and no analysis timeout.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: An MCP-compatible agent can discover the available tools and obtain
  the complete metrics of the example project in at most two tool calls, without
  shell access or tool-specific documentation.
- **SC-002**: 100% of metric values returned through the server match the CLI for
  the same input and configuration across all scenario fixtures.
- **SC-003**: 100% of exported artifacts are byte-identical to the CLI-generated
  artifact for the same input and configuration.
- **SC-004**: Twenty requests submitted concurrently — whether executed in
  parallel or queued by the server's concurrency limit — complete with correct,
  uncontaminated results, and the server remains responsive throughout.
- **SC-005**: The server remains available after one hundred consecutive invalid
  or failing requests, with zero restarts required.
- **SC-006**: The server is ready to serve requests within 5 seconds of launch in
  HTTP mode, and responds to the client's first request within 5 seconds in the
  standard-input/output mode.
- **SC-007**: Analyzing a 1,000-file project through the server completes within
  the existing 60-second target and within 10% of the CLI's time for the same
  input.
- **SC-008**: In HTTP mode with default settings, the server listens only on
  loopback and accepts zero connections from outside the local machine; any
  non-loopback host request is refused at startup.
- **SC-009**: 100% of rejected requests return an actionable message identifying
  the cause, with zero stack traces and zero server crashes.
- **SC-010**: Zero source files from the analyzed project are executed, and
  generated reports issue zero network requests when viewed.
- **SC-011**: A developer can configure a common MCP client from the README
  alone and complete a first analysis successfully in each supported transport.
- **SC-012**: In the standard-input/output mode, 100% of the bytes written to
  standard output belong to protocol messages, and a client can complete an
  analysis with its log stream captured separately on standard error.
- **SC-013**: Every HTTP startup records the serving endpoint, and 100% of tool
  calls in both transports record their outcome in the operator log (stderr in
  the standard-input/output mode), with zero analyzed source contents in log
  lines.
- **SC-014**: In 100% of concurrent same-destination export runs, the
  destination is always a complete artifact from one request — never a partial
  file — and the final content belongs to the last completed write. The public
  contract guarantees only atomic replacement and last-write-wins for
  destinations.

## Assumptions

- **Client compatibility**: agents connect through MCP-compatible clients that
  support HTTP or standard input/output transport; the product does not ship a
  client UI.
- **Tool surface**: confirmed as two focused tools — one for analysis returning
  structured data and one for exports in the four supported formats — rather
  than one tool per CLI flag. Exact tool names and parameter names are decided
  in the plan and documented in the README.
- **Transport scope**: HTTP and standard input/output are both in scope. HTTP is
  for clients that connect to an endpoint; standard input/output is for clients
  that launch the server process. Both serve local clients only, and the CLI
  remains the interface for humans and scripts.
- **Local-only operation**: this wave explicitly does not support external
  exposure or authentication. The operator runs the server on their own machine,
  HTTP binds to loopback, and any non-loopback host is refused. Token-based or
  OAuth access and TLS termination are recorded as a future roadmap item, not
  implemented here.
- **Default export behavior**: confirmed — without a destination, exports are
  returned inline; callers that cannot accept large payloads (notably for HTML)
  supply a destination. This adapts the CLI's file-oriented defaults to agent use
  while keeping the artifact content identical.
- **No caching**: confirmed — each tool call analyzes the current state of the
  files; results are not cached across calls, preserving freshness and
  determinism.
- **Concurrency and timeouts**: HTTP analyses are bounded at a fixed 8
  concurrent, with excess requests queued; the server imposes no analysis
  timeout and clients own their timeouts. Configurable limits, cancellation, and
  admission control are roadmap items.
- **Destination guarantees**: only atomic replacement and last-write-wins are
  promised; permission bits, ownership, and symbolic-link behavior are
  explicitly not guaranteed and MUST NOT be relied on.
- **Reused data contract**: the analysis result and export formats reuse the
  existing schema and rendering, so agents, JSON, CSV, HTML, and the terminal
  summary never diverge.
- **Working directory**: relative paths and default configuration discovery are
  resolved from the server process's working directory, mirroring the CLI.
- **Path scope**: confirmed — there is no sandbox or allowed-roots restriction.
  The server analyzes any path readable by its process, exactly like the CLI;
  the only guard is the upfront validation that each supplied path exists and is
  a directory or a `.rb` file. If no supplied path contains any Ruby file, the
  request is rejected as not Ruby; if Ruby files exist but exclusions leave the
  effective scope empty, the CLI's zero-package success is preserved. The AI
  agent only invokes the tool; the server performs the analysis.
- **Default port**: a single documented default port is chosen in the plan; the
  operator can always override it.
- **No new analysis semantics**: this feature adds no metrics, parser rules, or
  grouping strategies; any such change would require its own specification.

## Future Roadmap

The following capabilities are intentionally **out of scope for this wave** and
recorded so later work has a starting point:

- **External network exposure**: allowing the HTTP transport to bind a
  non-loopback interface, with an explicit operator opt-in and a documented
  access procedure.
- **Authentication and transport security**: bearer-token or OAuth 2.1 access
  control for external clients, and TLS termination guidance for operators.
- **Multi-user operation**: per-client isolation, quotas, and auditing beyond the
  single local operator.
- **Configurable concurrency and cancellation**: adjustable concurrency limits,
  request cancellation, and admission control beyond the fixed queueing policy
  of this wave.
- **Destination permission and symlink policies**: preserving existing modes,
  following symbolic links, or other configurable write policies.
- **Analysis result caching**: reusing results across calls or clients; this wave
  deliberately re-analyzes on every call for freshness and determinism.
