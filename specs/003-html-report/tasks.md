---

description: "Task list for the Interactive HTML Architecture Report feature"
---

# Tasks: Interactive HTML Architecture Report

**Input**: Design documents from `/specs/003-html-report/`
**Prerequisites**: `plan.md`, `spec.md`, `research.md`, `data-model.md`,
`contracts/`, `quickstart.md`

**Tests**: **REQUIRED**. The project constitution (Principle IV) and the
definition of done mandate Red-Green-Refactor, so every behavior change starts
with a failing RSpec spec. Golden-file comparisons, error branches, and the
1,000-package benchmark are part of the task list.

**Organization**: Tasks are grouped by user story so each story is independently
implementable, testable, and demonstrable.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an incomplete task)
- **[Story]**: `US1`, `US2`, `US3` — maps to the user stories in `spec.md`
- Every task includes an exact file path

## Path Conventions

Single Ruby gem project: `lib/package_metrics/`, `spec/`, `bin/`,
`examples/simple_app/`, `.github/workflows/`.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Make the gem ready to ship the template assets.

- [X] T001 [P] Add a failing spec `spec/package_metrics/gemspec_spec.rb` that
  loads `package-metrics.gemspec` and asserts the packaged files list includes
  `lib/package_metrics/report/templates/report.html.erb`, `report.css`, and
  `report.js`; create the three template files as placeholders (their content
  arrives in T014, T015, and T027) so the packaged list is complete and US1 has
  the assets it needs
- [X] T002 Update `package-metrics.gemspec` `spec.files` to include
  `lib/**/*.erb`, `lib/**/*.css`, and `lib/**/*.js` so T001 passes

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Shared data source and escaping that every report section uses.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete.

- [X] T003 [P] Add a failing spec `spec/package_metrics/report/payload_spec.rb`
  asserting `Report::Payload.call(result)` returns the documented schema-1.0
  hash and matches the values produced by `Report::JsonExporter.call(result)`
- [X] T004 Extract `Report::Payload` into `lib/package_metrics/report/payload.rb`
  from `lib/package_metrics/report/json_exporter.rb`, make the exporter delegate
  to it, and keep `spec/fixtures/expected/clean_layers.json` byte-identical at
  this step (the release version bump and golden regeneration happen in T036)
- [X] T005 [P] Add a failing spec
  `spec/package_metrics/report/html/escaping_spec.rb` covering `&`, `<`, `>`,
  `"`, `'`, nil input, and script-safe JSON containing `</script>`, U+2028, and
  U+2029; assert the explicit `\u003c`, `\u003e`, `\u0026`, `\u2028`, and
  `\u2029` escapes and that parsing the embedded JSON yields the original payload
- [X] T006 Implement `Report::Html::Escaping` in
  `lib/package_metrics/report/html/escaping.rb` with `escape` and `json_script`,
  using the explicit JSON escapes so decoded values are preserved

**Checkpoint**: `Payload` and escaping are green; report sections can be built.

---

## Phase 3: User Story 1 — Generate a self-contained report with one command (Priority: P1) 🎯 MVP

**Goal**: `package-metrics analyze lib/ --format html` writes one offline HTML
file with the overview, metadata, issue ranking, complete metrics table, details
placeholder, and skipped files, with values identical to JSON/summary.

**Independent Test**: analyze `spec/fixtures/projects/clean_layers` with
`--format html --output -`, then assert the document contains every section and
package, no `http://`, `https://`, or `src=` external reference, values equal to
the JSON export, and that an empty scope still produces a valid report.

### Tests for User Story 1 (write first, expect failure) ⚠️

- [X] T007 [P] [US1] Add failing spec `spec/package_metrics/report/html/package_view_spec.rb`
  for deterministic `pkg-NNNN` ids, two/four-decimal formatting, zone symbols,
  threshold statuses, and related-package links
- [X] T008 [P] [US1] Add failing spec `spec/package_metrics/report/html/view_spec.rb`
  for overview values, metadata rows, legends, ordered table data, skipped-file
  rows (path, reason, message, path order) and the empty-skipped state, and the
  empty-analysis state
- [X] T009 [P] [US1] Add failing spec `spec/package_metrics/report/html_exporter_spec.rb`
  for the document skeleton, all required sections, default title, repeated-call
  byte identity, no external resource references, and empty scope
- [X] T010 [P] [US1] Extend `spec/package_metrics/cli_spec.rb` with failing cases
  for `--format html`, the default `tmp/package_metrics/report.html` destination,
  `--output -`, and empty-scope report generation

### Implementation for User Story 1

- [X] T011 [US1] Implement `Report::Html::PackageView` in
  `lib/package_metrics/report/html/package_view.rb`
- [X] T012 [US1] Implement `Report::Html::View` in
  `lib/package_metrics/report/html/view.rb` (depends on T011)
- [X] T013 [US1] Implement `Report::HtmlExporter` in
  `lib/package_metrics/report/html_exporter.rb`, reading the template assets
  relative to `__dir__` and injecting CSS/JS (placeholders from T001; depends on
  T006, T012)
- [X] T014 [P] [US1] Create `lib/package_metrics/report/templates/report.html.erb`
  with the `doctype`/`lang`/viewport skeleton, skip link, header, and the
  `#overview`, `#analysis-metadata`, `#ranking`, `#main-sequence` placeholder,
  `#packages` table, `#package-details` guidance, and `#skipped-files` sections
- [X] T015 [P] [US1] Create `lib/package_metrics/report/templates/report.css`
  with light/dark custom properties, 16 px body text, responsive table wrapper,
  and `:focus-visible` styles
- [X] T016 [US1] Wire requires in `lib/package_metrics.rb`; ensure
  `lib/package_metrics/report/json_exporter.rb` requires `Report::Payload`
  (T004 already replaced its private payload builder)
- [X] T017 [US1] Update `lib/package_metrics/cli.rb`: add `html` to `FORMATS`,
  render via `Report::HtmlExporter`, keep the default destination, allow
  `--output -`, and write the report on empty scope; update help text
- [X] T018 [US1] Create `spec/integration/html_report_end_to_end_spec.rb`
  covering report generation, section presence, JSON parity, offline references
  (no external references that would fail from a static server), skipped-file
  content and empty state, and empty scope
- [X] T019 [US1] Update `README.md` with HTML usage basics: `--format html`, the
  default path, and the self-contained/offline behavior (interactions in T030;
  full reference in T039)

**Checkpoint**: US1 is independently functional — a shareable offline report
with overview and full metrics table.

---

## Phase 4: User Story 2 — Explore the main sequence and dependencies (Priority: P2)

**Goal**: Add the `A × I` diagram, sortable/filterable table, top-10 ranking,
package details selection, and light/dark toggle — static content first, then
progressive enhancement.

**Independent Test**: generate a report for `clean_layers`; assert SVG marker
coordinates/shapes for known metrics, the main sequence and zone boundaries, a
ranking of at most 10 packages, sort/filter attributes, the details region, the
embedded JSON block, and that the table remains complete in the markup (no-JS).

### Tests for User Story 2 (write first, expect failure) ⚠️

- [X] T020 [P] [US2] Add failing spec `spec/package_metrics/report/html/scatter_plot_spec.rb`
  for corner coordinates, zone boundary equations, per-zone marker shapes,
  escaped `<title>` text, and deterministic output
- [X] T021 [P] [US2] Add failing spec `spec/package_metrics/report/html/accessibility_spec.rb`
  for landmarks, skip link, table caption/`scope`, `aria-sort`, labelled filters,
  the enumerated sortable columns and first-click ascending rule, text+symbol
  statuses, and toggle `aria-pressed`
- [X] T022 [P] [US2] Extend `spec/package_metrics/report/html/view_spec.rb` with
  failing assertions for chart points, top-10 ranking, `data-*` attributes equal
  to the displayed two-decimal cells, embedded JSON round-trip identity with
  `Payload`, and package/related links

### Implementation for User Story 2

- [X] T023 [US2] Implement `Report::Html::ScatterPlot` in
  `lib/package_metrics/report/html/scatter_plot.rb` (axes, `A + I = 1`,
  `A + I = 0.3`/`1.7` boundaries, shaded zone triangles, shape-coded markers)
- [X] T024 [US2] Extend `lib/package_metrics/report/html/package_view.rb` with
  chart points, data attributes, and dependency/dependent links
- [X] T025 [US2] Extend `lib/package_metrics/report/html/view.rb` with the
  scatter plot, top-10 ranking, embedded JSON, and legend data
- [X] T026 [US2] Extend `lib/package_metrics/report/templates/report.html.erb`
  with the SVG section and legend, sortable headers, filter controls, theme
  toggle, details region, and the `application/json` data block
- [X] T027 [P] [US2] Create `lib/package_metrics/report/templates/report.js`
  implementing sort, filter, selection/fragment, and theme toggle with
  `textContent`, no `innerHTML`, and `try/catch` storage access
- [X] T028 [P] [US2] Extend `lib/package_metrics/report/templates/report.css`
  with diagram, legend, badge, selection, and dark-theme styles
- [X] T029 [US2] Extend `spec/integration/html_report_end_to_end_spec.rb` for the
  SVG, top-10 ranking, embedded JSON parity, and no-script table completeness
- [X] T030 [US2] Update `README.md` with the interactions section only:
  sorting/filtering/selection, no-JS fallback, and theme persistence behavior
  (T039 merges the full reference)

**Checkpoint**: US1 and US2 both work; the report is navigable and accessible.

---

## Phase 5: User Story 3 — Configure and automate the report (Priority: P3)

**Goal**: Add `report.title`/`report.output` configuration, `--report-title`,
CLI precedence, clean write failures, a byte-stable golden file, the benchmark
stage, and the CI/docs integration.

**Independent Test**: configure a title/destination in YAML, generate twice, and
assert the configured values, CLI overrides, byte-identical files, a golden-file
match, and exit code 2 with a clean message for an unwritable destination.

### Tests for User Story 3 (write first, expect failure) ⚠️

- [X] T031 [P] [US3] Extend `spec/package_metrics/configuration_spec.rb` for
  `report.title`/`report.output` validation, unknown-key warnings in file mode,
  strict errors in hash mode (including rejecting `report` in a programmatic
  hash), and precedence data
- [X] T032 [P] [US3] Extend `spec/package_metrics/cli_spec.rb` for
  `--report-title`, `report.title`/`report.output` precedence, and an unwritable
  destination producing `cannot write …` on `stderr` with exit 2 and no
  backtrace (cover the HTML destination and one non-HTML format)
- [X] T033 [P] [US3] Extend `spec/integration/cli_end_to_end_spec.rb` with the
  HTML golden comparison, two-run determinism, and an absolute-path input
  reported as provided; extend `spec/integration/html_report_end_to_end_spec.rb`
  with config precedence, a special-character escaping corpus, and decoded
  embedded JSON equal to the JSON export

### Implementation for User Story 3

- [X] T034 [US3] Add the `report` section to
  `lib/package_metrics/configuration.rb` (`title`, `output`, defaults, validation,
  file warnings, strict hash errors); keep `report` out of the programmatic hash
  allow-list so hash mode rejects it as an unknown key
- [X] T035 [US3] Update `lib/package_metrics/cli.rb` with `--report-title`,
  title/destination precedence, and `SystemCallError` handling that reports
  `cannot write <path>: <reason>` and returns exit 2 for every format
- [X] T036 [US3] Decide and apply the release version (the new public API is
  documented `@since 0.2.0`): bump `PackageMetrics::VERSION`, regenerate
  `spec/fixtures/expected/clean_layers.json` so `tool_version` matches, then
  generate `spec/fixtures/expected/clean_layers.html` after the US2 markup is
  final, from `spec/fixtures/projects/clean_layers` (run before T041)
- [X] T037 [P] [US3] Update `examples/simple_app/.package_metrics.yml` so the
  `report` comment reflects that the section is now effective
- [X] T038 [P] [US3] Add an `html_export` stage to
  `spec/benchmarks/analysis_benchmark.rb` for 1,000 synthetic packages,
  measuring render time and output size
- [X] T039 [US3] Complete the `README.md` reference: `--report-title`,
  `report.title`/`report.output`, defaults, precedence, no-JS behavior, theme,
  browser support, static-server usage, write-failure behavior for every format,
  limitations, and the benchmark results table
- [X] T040 [US3] Update `.github/workflows/ci.yml` so the example step generates
  the HTML report through Docker Compose

**Checkpoint**: All three stories work; the report is configurable and CI-ready.

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Final gates, measurements, and manual validation.

- [X] T041 Run the complete Docker quality gates and fix any failures:
  `docker compose run --rm app bundle exec rspec`,
  `COVERAGE=true docker compose run --rm app bundle exec rspec`, and
  `docker compose run --rm app bundle exec rubocop`
- [ ] T042 Validate `specs/003-html-report/quickstart.md` in a browser from both
  `file://` and a static HTTP server: zero requests, no-script table, keyboard
  navigation, 200% zoom and text spacing, 320 px width, contrast in both themes,
  theme persistence, and write-failure exit code
  *(Pending: the implementation environment has no browser. The Ruby-side
  behavior — zero external references, static markup completeness, escaping,
  determinism, and the write-failure exit code — is covered by the suite; the
  visual, keyboard, zoom, and contrast checks remain a manual step.)*
- [X] T043 Record the `html_export` benchmark time and report size for 1,000
  packages in the `README.md` performance section
- [X] T044 Re-run `specs/003-html-report/checklists/html-report.md` against the
  final artifacts (`spec.md`, `plan.md`, `contracts/`, `README.md`) and resolve
  any regression before merge

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: No dependencies — start immediately.
- **Foundational (Phase 2)**: Depends on Setup; blocks all stories.
- **User Stories (Phases 3–5)**: Depend on Foundational; implement in priority
  order, though US3's config/CLI work may start after US1.
- **Polish (Phase 6)**: Depends on all stories complete.

### User Story Dependencies

- **US1 (P1)**: No dependency on other stories — MVP.
- **US2 (P2)**: Depends on US1 (uses `HtmlExporter`, `View`, templates).
- **US3 (P3)**: Depends on US1 for config/CLI; the version bump and golden
  regeneration (T036) depend on US2's final markup and must run before the
  quality gates (T041).

### Within Each User Story

- Tests first (T007–T010, T020–T022, T031–T033), failing before implementation.
- `PackageView` → `View` → `HtmlExporter` → `CLI` → integration.
- ERB/CSS/JS template tasks touch different files and may run in parallel once
  the view model exists.
- Golden files are generated only after the markup is final.

### Parallel Opportunities

- T001, T003, T005, T007–T010, T020–T022, T031–T033 marked [P] (separate files).
- T014 and T015 (ERB and CSS) can run together.
- T027 and T028 (JS and CSS) can run together.
- T037, T038, and T040 (example config, benchmark, CI) are independent files.
- Different user stories can be staffed in parallel only where the dependency
  graph allows; US2 and US3 share template/CLI surfaces, so serial execution is
  safer.

---

## Parallel Example: User Story 1

```bash
# Tests first (all fail):
Task: "PackageView spec in spec/package_metrics/report/html/package_view_spec.rb"
Task: "View spec in spec/package_metrics/report/html/view_spec.rb"
Task: "HtmlExporter spec in spec/package_metrics/report/html_exporter_spec.rb"
Task: "CLI html spec in spec/package_metrics/cli_spec.rb"

# Then templates in parallel once the view model exists:
Task: "report.html.erb skeleton in lib/package_metrics/report/templates/report.html.erb"
Task: "report.css tokens in lib/package_metrics/report/templates/report.css"
```

## Parallel Example: User Story 2

```bash
Task: "ScatterPlot spec in spec/package_metrics/report/html/scatter_plot_spec.rb"
Task: "Accessibility spec in spec/package_metrics/report/html/accessibility_spec.rb"
Task: "report.js interactions in lib/package_metrics/report/templates/report.js"
Task: "report.css diagram styles in lib/package_metrics/report/templates/report.css"
```

## Parallel Example: User Story 3

```bash
Task: "Configuration spec in spec/package_metrics/configuration_spec.rb"
Task: "CLI precedence spec in spec/package_metrics/cli_spec.rb"
Task: "Example config comment in examples/simple_app/.package_metrics.yml"
Task: "Benchmark html_export stage in spec/benchmarks/analysis_benchmark.rb"
Task: "CI example step in .github/workflows/ci.yml"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1 (setup) and Phase 2 (foundational).
2. Complete Phase 3 (US1).
3. **STOP and VALIDATE**: generate `clean_layers` HTML, confirm sections,
   offline behavior, JSON parity, and empty scope.
4. Demo the shareable report.

### Incremental Delivery

1. Setup + Foundational → shared `Payload` and escaping.
2. US1 → offline report with overview and table (MVP).
3. US2 → diagram, sorting/filtering, details, theme.
4. US3 → configuration, precedence, write failures, golden file, benchmark, CI.
5. Polish → Docker gates, manual browser validation, measurements.

### Notes

- Commit after each task or logical group, using Conventional Commits in English.
- Verify each test fails before implementing (Red-Green-Refactor).
- Keep `spec/fixtures/expected/clean_layers.json` unchanged through the Payload
  extraction (T004); T036 regenerates it after the release version bump, so the
  golden always reflects the shipped `tool_version`.
- Do not add a browser or JavaScript runtime to the test suite; SC-007 is
  validated manually through the quickstart and the Ruby benchmark.
