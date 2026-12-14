# Tasks: Architectural Analysis Backend

**Input**: Design documents from `/specs/001-analysis-backend/`
**Prerequisites**: `plan.md`, `spec.md`, `research.md`, `data-model.md`, `contracts/`, `quickstart.md`

**Tests**: **REQUIRED.** The project constitution (Principle IV) and `AGENT.md`
make Red-Green-Refactor mandatory. Every behavior task is preceded by a failing
spec in the same phase; test tasks MUST be written and observed failing before
their implementation tasks start.

**Scope note**: HTML/ERB report generation is deferred to the separate frontend
feature that consumes the FR-010 data contract. The maintainer approved this
scope decision on 2026-12-14; it is recorded as a justified Principle VI
violation in `plan.md` Complexity Tracking and in the spec Clarifications. The
`--format html` rejection in this delivery is therefore intentional.

**Organization**: Tasks are grouped by user story so each story is an
independently testable increment.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependency on an incomplete task)
- **[Story]**: User story label (`[US1]`, `[US2]`, `[US3]`) — present only in story phases
- Every task names the exact file path it creates or edits

## Path Conventions

Single Ruby gem at the repository root: `lib/package_metrics/`, `bin/`, `spec/`,
`examples/`. No `src/` or `tests/` directories.

---

## Phase 1: Setup (Shared Infrastructure)

**Purpose**: Gem skeleton, tooling, Docker/CI environment, and the example project.

- [X] T001 Create gem metadata in `package-metrics.gemspec` (name `package-metrics`, version from `PackageMetrics::VERSION`, `required_ruby_version >= 3.1`, runtime dependency `prism ~> 1.0`, development dependencies rspec, factory_bot, rubocop, rubocop-rspec, rake, benchmark-ips, stackprof, executable `bin/package-metrics`, files list per plan.md)
- [X] T002 Create `Gemfile` referencing the gemspec and generate the pinned `Gemfile.lock` with `bundle install`
- [X] T003 [P] Create `Rakefile` with `spec` and `rubocop` tasks and a default task running both
- [X] T004 [P] Create `.rspec` (`--require spec_helper`, color, format) and `.rubocop.yml` (target Ruby 3.1+, `rubocop-rspec`, project exclusions for `examples/` and `spec/fixtures/`)
- [X] T005 [P] Create `lib/package_metrics/version.rb` (`VERSION = "0.1.0"`) and `lib/package_metrics.rb` requiring **only** `package_metrics/version` and defining the `PackageMetrics` module (`errors` is added in T012)
- [X] T006 Create executable `bin/package-metrics` (`#!/usr/bin/env ruby`, requires `package_metrics`, delegates to `PackageMetrics::CLI.run(ARGV)`, exits with its code)
- [X] T007 [P] Create the spec harness: `spec/spec_helper.rb` (requires `package_metrics`, loads `spec/support/**/*.rb` and `spec/factories/**/*.rb`, configures FactoryBot) and `spec/support/` helpers for fixture paths
- [X] T008 [P] Create `Dockerfile` (`ruby:3.3-slim`, `build-essential`, `BUNDLE_PATH=/usr/local/bundle`) and `docker-compose.yml` (`app` service mounting the repo, canonical commands per quickstart.md)
- [X] T009 [P] Create `.github/workflows/ci.yml` (GitHub Actions; adapt the file if the repository uses another provider) running in the **same** `ruby:3.3-slim` image: `bundle install`, `bundle exec rspec`, and `bundle exec rubocop`; the example-analysis step is added in T097 after US2 delivers `--format`
- [X] T010 [P] Create the example project `examples/simple_app/lib/simple_app/{core,billing,customers,web}.rb` with known dependencies and `examples/simple_app/.package_metrics.yml` matching contracts/configuration.md
- [X] T011 [P] Create `.gitignore` (exclude `tmp/`, `coverage/`, `*.gem`, `.bundle/`, `vendor/bundle/`, `.env*`, editor files) without ignoring `Gemfile.lock`

---

## Phase 2: Foundational (Blocking Prerequisites)

**Purpose**: Parsing pipeline, parser entities, registry, shared fixtures, and
error types. Every user story consumes these records, so this phase blocks all
stories.

**⚠️ CRITICAL**: No user story work can begin until this phase is complete.

- [X] T012 Create `lib/package_metrics/errors.rb` (`Error`, `ConfigurationError`, `PathError`, `AnalysisError`), add `require "package_metrics/errors"` to `lib/package_metrics.rb`, and write `spec/package_metrics/errors_spec.rb` covering inheritance and messages
- [X] T013 [P] Create `lib/package_metrics/parser/type_definition.rb` (frozen fields per data-model §5, identity by `qualified_name`, anonymous `synthetic_id`) with `spec/package_metrics/parser/type_definition_spec.rb` and factory `spec/factories/type_definition.rb`
- [X] T014 [P] Create `lib/package_metrics/parser/method_definition.rb` (`:instance`/`:class`, visibility, `abstract?` recognizing `raise`/`fail NotImplementedError` bodies including `NotImplementedError.new`) with `spec/package_metrics/parser/method_definition_spec.rb`
- [X] T015 [P] Create `lib/package_metrics/parser/reference.rb` (`raw_name`, `absolute`, `lexical_nesting`, `source_namespace`, location) with `spec/package_metrics/parser/reference_spec.rb` and factory `spec/factories/reference.rb`
- [X] T016 [P] Create `lib/package_metrics/parser/load_directive.rb` (`:require`/`:require_relative`/`:require_all`, `raw_path`, `resolution` enum per data-model §7.1) with `spec/package_metrics/parser/load_directive_spec.rb`
- [X] T017 [P] Create `lib/package_metrics/parser/source_file.rb` (absolute/relative POSIX path, status `:pending`/`:analyzed`/`:skipped`, skip reasons, single read with explicit UTF-8 handling and short sanitized error messages) with `spec/package_metrics/parser/source_file_spec.rb` covering valid, unreadable, and invalid-encoding files
- [X] T018 [P] Create `lib/package_metrics/parser/file_discovery.rb` (`**/*.rb` under each path, deduplication by absolute path, exclusion via `File.fnmatch` with `FNM_PATHNAME | FNM_EXTGLOB` on relative POSIX paths, sorted `relative_path`) with `spec/package_metrics/parser/file_discovery_spec.rb`
- [X] T019 [P] Create `lib/package_metrics/parser/analyzed_file.rb` (compact record with `types`, `methods`, `references`, `load_directives`, skip fields) with `spec/package_metrics/parser/analyzed_file_spec.rb`
- [X] T020 Create `lib/package_metrics/parser/visitor.rb` extracting **type definitions** (`class`, `module`, nested declarations, `module Foo::Bar`, anonymous classes, `Foo = Struct.new`, `Foo = Class.new`, reopening identity) with the type-extraction examples in `spec/package_metrics/parser/visitor_spec.rb`
- [X] T021 Extend `lib/package_metrics/parser/visitor.rb` to extract **method definitions** (instance/class methods, `class << self`, visibility changes, `attr_reader`/`attr_writer`/`attr_accessor` as concrete, abstract-body detection) with method examples in `spec/package_metrics/parser/visitor_spec.rb`
- [X] T022 Extend `lib/package_metrics/parser/visitor.rb` to extract **constant references** (`ConstantReadNode`, `ConstantPathNode`, absolute `::Foo`, lexical nesting innermost→outermost) with reference examples in `spec/package_metrics/parser/visitor_spec.rb`
- [X] T023 Extend `lib/package_metrics/parser/visitor.rb` to extract **load directives** (`require`, `require_relative`, `require_all`, literal string vs. dynamic argument) with load examples in `spec/package_metrics/parser/visitor_spec.rb`
- [X] T024 [P] Create `lib/package_metrics/graph/type_registry.rb` (FQN → merged `TypeDefinition`, reopening aggregation, concrete-prevails rule, lookup by exact FQN and by namespace) with `spec/package_metrics/graph/type_registry_spec.rb`
- [X] T025 [P] Create fixtures `spec/fixtures/projects/clean_layers/`, `spec/fixtures/projects/cyclic_dependencies/`, and `spec/fixtures/projects/god_package/` as small real Ruby projects with commented, hand-verifiable dependencies
- [X] T026 [P] Create fixtures `spec/fixtures/projects/abstractness/` (modules, abstract class, concrete class, service object with `self.call`, reopened class), `spec/fixtures/projects/multi_file_namespace/`, and `spec/fixtures/projects/external_constants/`
- [X] T027 [P] Create fixtures `spec/fixtures/projects/invalid_files/` (syntax error and invalid encoding), `spec/fixtures/projects/load_directives/` (`require`, `require_relative`, `require_all`, external target, ambiguous path, dynamic load), and `spec/fixtures/projects/empty_scope/` (no `.rb` files)

**Checkpoint**: Parser pipeline and fixtures are ready; story implementation can begin.

---

## Phase 3: User Story 1 - Analyze a project and obtain metrics per package (Priority: P1) 🎯 MVP

**Goal**: Discover and parse the project, resolve namespaces and loads, build the
package dependency graph, calculate `Ca`, `Ce`, `A`, `I`, `D`, `zone`, and expose
the result through the terminal summary and the `PackageMetrics.analyze` API.

**Independent Test**: Run the analysis over `spec/fixtures/projects/clean_layers`
and `examples/simple_app/lib`; verify every package appears with the five metrics
and dependency/dependent lists equal to hand-calculated values, that external
constants are ignored, and that `require_relative`/`require`/`require_all` edges
are present.

### Tests for User Story 1 (write first, observe failing)

- [X] T028 [P] [US1] Create `spec/package_metrics/graph/namespace_resolver_spec.rb` covering lexical nesting, absolute `::` references, longest defined prefix, root resolution, unresolved external names, and per-analysis memoization
- [X] T029 [P] [US1] Create `spec/package_metrics/graph/package_spec.rb` covering the data-model §8 invariants (A/I/D formulas, zero-guard, sorted lists, no self-dependency, dependents/dependencies symmetry)
- [X] T030 [P] [US1] Create `spec/package_metrics/graph/dependency_graph_spec.rb` covering distinct-package counting, self-edge exclusion, duplicate-origin collapse, and `dependencies_of`/`dependents_of` queries
- [X] T031 [P] [US1] Create `spec/package_metrics/metrics/abstractness_spec.rb` with hand-calculated values (0/1 type, modules abstract, class-only-methods concrete, abstract class per FR-005)
- [X] T032 [P] [US1] Create `spec/package_metrics/metrics/afferent_coupling_spec.rb` with hand-calculated distinct-dependent counts
- [X] T033 [P] [US1] Create `spec/package_metrics/metrics/efferent_coupling_spec.rb` with hand-calculated distinct-dependency counts
- [X] T034 [P] [US1] Create `spec/package_metrics/metrics/instability_spec.rb` including the `Ca + Ce == 0 ⇒ 0.0` guard
- [X] T035 [P] [US1] Create `spec/package_metrics/metrics/distance_spec.rb` covering `|A + I − 1|` boundary values
- [X] T036 [P] [US1] Create `spec/package_metrics/metrics/zone_spec.rb` covering `pain`, `uselessness`, `adequate`, and the `distance >= 0.7`/midpoint `0.5` boundaries
- [X] T037 [P] [US1] Create `spec/package_metrics/graph/load_target_resolver_spec.rb` covering `require_relative` exact resolution, `require` exact-then-unique-suffix, `require_all` directory expansion, ambiguous, external, and dynamic targets
- [X] T038 [P] [US1] Create `spec/package_metrics/graph/package_builder_spec.rb` covering namespace grouping (immediate namespace package, namespaces without own types, `(root)` package, multi-file namespace aggregation)
- [X] T039 [P] [US1] Create `spec/package_metrics/report/overview_spec.rb`, `spec/package_metrics/report/ranking_spec.rb`, and `spec/package_metrics/report/skipped_file_spec.rb` covering totals, average distance (4 decimals, `0.0` empty), ranking tie-break order, and skipped-file fields
- [X] T040 [P] [US1] Create `spec/package_metrics/analysis_spec.rb` covering the orchestration: single read/parse per file, analyzed vs. skipped files, empty scope, deterministic ordering, and edges from both constants and loads
- [X] T041 [P] [US1] Create `spec/package_metrics/report/summary_spec.rb` asserting the exact English layout from contracts/report-data.md (header, totals line, metrics table, top issues) derived only from `AnalysisResult`
- [X] T042 [P] [US1] Create `spec/package_metrics/public_api_spec.rb` covering `PackageMetrics.analyze` with `String`, `Array`, and `Pathname` paths plus `root:`; `Package#` readers; `AnalysisResult#package(name)`; `PathError` for missing paths; and the guarantees: concurrent calls are independent, no mutable global state, no network, and `AnalysisResult` does not respond to `to_json`/`to_csv`
- [X] T043 [P] [US1] Create `spec/package_metrics/cli_spec.rb` covering `analyze PATHS` producing the summary on stdout, `--version`, `--help`, nonexistent path → exit 2, **no paths → exit 2**, and empty scope → warning on stderr with exit 0
- [X] T044 [P] [US1] Create `spec/integration/analysis_fixtures_spec.rb` asserting hand-calculated package metrics and edges for `clean_layers`, `cyclic_dependencies`, `god_package`, `abstractness`, `multi_file_namespace`, `external_constants`, `load_directives`, and `invalid_files` (file in `skipped_files`, analysis continues)

### Implementation for User Story 1

- [X] T045 [P] [US1] Implement `lib/package_metrics/graph/namespace_resolver.rb` (lexical nesting outward, absolute from root, longest defined prefix, memoized per analysis)
- [X] T046 [P] [US1] Implement `lib/package_metrics/graph/package.rb` (frozen value object with derived A/I/D/zone and sorted lists) and factory `spec/factories/package.rb`
- [X] T047 [P] [US1] Implement `lib/package_metrics/graph/dependency.rb` (frozen source/target/origin, equality by pair, no self-edge)
- [X] T048 [US1] Implement `lib/package_metrics/graph/dependency_graph.rb` (ordered packages map, edge `Set`, `O(V + E)` `Ca`/`Ce` and queries) and factory `spec/factories/dependency_graph.rb`
- [X] T049 [P] [US1] Implement `lib/package_metrics/metrics/calculator.rb` (common contract) and `lib/package_metrics/metrics/abstractness.rb`
- [X] T050 [P] [US1] Implement `lib/package_metrics/metrics/afferent_coupling.rb`
- [X] T051 [P] [US1] Implement `lib/package_metrics/metrics/efferent_coupling.rb`
- [X] T052 [P] [US1] Implement `lib/package_metrics/metrics/instability.rb` (zero guard)
- [X] T053 [P] [US1] Implement `lib/package_metrics/metrics/distance.rb`
- [X] T054 [P] [US1] Implement `lib/package_metrics/metrics/zone.rb` (constants `ZONE_DISTANCE_THRESHOLD = 0.7`, `ZONE_MIDPOINT = 0.5`)
- [X] T055 [US1] Implement `lib/package_metrics/graph/load_target_resolver.rb` and emit `:load` edges from every package in the requiring file to every package in each resolved file
- [X] T056 [US1] Implement `lib/package_metrics/graph/package_builder.rb` with an injected grouping strategy, plus `lib/package_metrics/graph/grouping/namespace_grouping.rb` for the default immediate-namespace rule
- [X] T057 [P] [US1] Implement `lib/package_metrics/report/overview.rb` (totals, average distance, zone counts, skipped count; `packages_above_distance` stays `0` until US2)
- [X] T058 [P] [US1] Implement `lib/package_metrics/report/ranking.rb` (D desc, `Ca + Ce` desc, name asc)
- [X] T059 [P] [US1] Implement `lib/package_metrics/report/skipped_file.rb`
- [X] T060 [US1] Implement `lib/package_metrics/report/analysis_result.rb` with immutable metadata (paths, grouping, excludes, thresholds, `fail_above_distance`), packages, overview, ranking, and skipped files; add factory `spec/factories/analysis_result.rb` and `spec/package_metrics/report/analysis_result_spec.rb` for schema/tool version and determinism
- [X] T061 [US1] Implement `lib/package_metrics/analysis.rb` orchestrating discovery → parse once → registry → reference/load resolution → package building → graph → metrics → `AnalysisResult`
- [X] T062 [US1] Implement `lib/package_metrics/report/summary.rb` (English terminal text from contracts/report-data.md, no I/O)
- [X] T063 [US1] Implement `PackageMetrics.analyze` in `lib/package_metrics.rb` (normalize `String`/`Pathname`/`Array`, resolve `root`, validate existence with `PathError`, build `AnalysisResult` with the defaults; the programmatic `config:` parameter is completed in US3, T089)
- [X] T064 [US1] Implement `lib/package_metrics/cli.rb` with `OptionParser`: `analyze` subcommand, positional paths, `--version`, `--help`, terminal summary on stdout, exit codes 0/2 (including the no-paths/no-config usage error), and warnings on stderr
- [X] T065 [US1] Run `bundle exec rspec spec/package_metrics spec/integration/analysis_fixtures_spec.rb` and fix failures until the US1 independent test passes

**Checkpoint**: US1 is fully functional and is the MVP.

---

## Phase 4: User Story 2 - Consume results and enforce thresholds in CI (Priority: P2)

**Goal**: Export `AnalysisResult` as deterministic JSON and CSV, report all three
thresholds with per-package status, and fail the process only when
`--fail-above-distance` is violated.

**Independent Test**: Export `clean_layers` as JSON and CSV and compare both with
the summary and the hand-calculated golden files; run with a violated
`--fail-above-distance` and observe exit 1, and without a violation exit 0;
confirm `Ca`/`Ce` thresholds never change the exit code.

### Tests for User Story 2 (write first, observe failing)

- [X] T066 [P] [US2] Create `spec/package_metrics/report/threshold_status_spec.rb` covering `ok`, `exceeded`, `not_configured` and `value > limit` semantics for distance/afferent/efferent
- [X] T067 [P] [US2] Create `spec/package_metrics/report/json_exporter_spec.rb` asserting the exact contracts/report-data.md shape: `schema_version`, `tool_version`, `analysis`, `overview`, sorted `packages`, name-only `ranking`, `skipped_files`, and the root `threshold_statuses` array (distinct from `analysis.thresholds`); null thresholds; 4-decimal numbers; no timestamps or absolute paths
- [X] T068 [P] [US2] Create `spec/package_metrics/report/csv_exporter_spec.rb` asserting the 14-column header, sorted rows, 4-decimal metrics, `;`-separated sorted lists, `not_configured` statuses, and RFC 4180 quoting of names containing commas/quotes
- [X] T069 [P] [US2] Extend `spec/package_metrics/report/analysis_result_spec.rb` for `threshold_statuses`, `overview.packages_above_distance`, and `fail_above_distance` metadata
- [X] T070 [US2] Extend `spec/package_metrics/cli_spec.rb` for `--format json|csv`, `--output -` and file destinations, creation of missing parent directories for the default `tmp/package_metrics/report.<format>`, `--fail-above-distance` exit 0/1, `--threshold-distance`/`--threshold-afferent`/`--threshold-efferent`, `--thresholds` output, and `--format html` → exit 2 with the scope message
- [X] T071 [P] [US2] Create `spec/integration/cli_end_to_end_spec.rb` with `Open3` for the full CLI flow and golden-file comparison of `clean_layers` JSON/CSV (hand-compute expected values from the fixture and write `spec/fixtures/expected/clean_layers.json` — using the root `threshold_statuses` key — and `.csv` first), plus a run-twice determinism assertion

### Implementation for User Story 2

- [X] T072 [P] [US2] Implement `lib/package_metrics/report/threshold_status.rb` (per package and configured metric)
- [X] T073 [US2] Extend `lib/package_metrics/report/analysis_result.rb` and `lib/package_metrics/report/overview.rb` with `threshold_statuses`, `packages_above_distance`, and gate metadata
- [X] T074 [P] [US2] Implement `lib/package_metrics/report/json_exporter.rb` as a pure function over `AnalysisResult`, emitting the root `threshold_statuses` array
- [X] T075 [P] [US2] Implement `lib/package_metrics/report/csv_exporter.rb` using stdlib `CSV` with RFC 4180 quoting
- [X] T076 [US2] Extend `lib/package_metrics/cli.rb` with `--format`, `--output` (`-` = stdout, default `tmp/package_metrics/report.<format>`, creating parent directories), threshold options, `--thresholds`, `--fail-above-distance` gate returning exit 1, and `html` rejection with exit 2
- [X] T077 [US2] Emit skipped-file, empty-scope, and informational threshold output on the correct streams in `lib/package_metrics/cli.rb` and `lib/package_metrics/report/summary.rb`
- [X] T078 [US2] Regenerate/verify `spec/fixtures/expected/clean_layers.json` and `.csv` against the hand calculation and contract, keeping `schema_version` `"1.0"`
- [X] T079 [US2] Run `bundle exec rspec spec/package_metrics/report spec/package_metrics/cli_spec.rb spec/integration/cli_end_to_end_spec.rb` and fix failures until the US2 independent test passes

**Checkpoint**: US1 and US2 both work independently.

---

## Phase 5: User Story 3 - Configure the analysis for the project context (Priority: P3)

**Goal**: Load `.package_metrics.yml` (or `--config`), apply exclusions, grouping,
and thresholds with `CLI > file > defaults` precedence, and declare the effective
values in the result metadata.

**Independent Test**: Run with only a configuration file and confirm paths,
exclusions, grouping, and thresholds are applied; override `--grouping` and add
`--exclude` on the CLI and confirm precedence and the metadata actually used.

### Tests for User Story 3 (write first, observe failing)

- [ ] T080 [P] [US3] Create `spec/package_metrics/configuration_spec.rb` covering YAML loading with `safe_load`, defaults, `paths`/`exclude`/`grouping`/`thresholds`, **invalid YAML**, explicit `--config` file missing, validation errors (empty paths, bad grouping, out-of-range distance, negative couplings), programmatic Hash with an unknown key raising `ConfigurationError`, unknown-key collection for warnings, and the ignored reserved `report` key; also extend `spec/package_metrics/public_api_spec.rb` for `PackageMetrics.analyze` accepting the programmatic `config:` Hash
- [ ] T081 [P] [US3] Create `spec/package_metrics/graph/grouping/file_grouping_spec.rb` (package = relative POSIX file path)
- [ ] T082 [P] [US3] Create `spec/package_metrics/graph/grouping/class_grouping_spec.rb` (package = qualified name; anonymous synthetic id)
- [ ] T083 [US3] Extend `spec/package_metrics/cli_spec.rb` for `--config FILE`, explicit config file missing → exit 2, **no paths and no configuration → exit 2**, default `.package_metrics.yml` discovery, positional paths replacing file paths, additive `--exclude`, `--grouping`/threshold replacement, and conflicting CLI-over-file precedence
- [ ] T084 [US3] Create `spec/integration/configuration_spec.rb` asserting a config-only run applies paths/exclusions/grouping/thresholds, excluded files and packages never appear, `metadata` reports the effective values, and **exclusions that remove the entire scope** produce an empty result, an explicit warning, and exit 0

### Implementation for User Story 3

- [ ] T085 [P] [US3] Implement `lib/package_metrics/configuration.rb` (file loading with `safe_load`, merge of defaults/file/programmatic hash, validation raising `ConfigurationError`, collected unknown-key warnings)
- [ ] T086 [P] [US3] Implement `lib/package_metrics/graph/grouping/file_grouping.rb`
- [ ] T087 [P] [US3] Implement `lib/package_metrics/graph/grouping/class_grouping.rb`
- [ ] T088 [US3] Wire strategy selection into `lib/package_metrics/graph/package_builder.rb` and `lib/package_metrics/analysis.rb` for `:namespace`, `:file`, `:class`
- [ ] T089 [US3] Extend `lib/package_metrics/cli.rb` with `--config`, `--grouping`, repeatable `--exclude`, and CLI-over-file merging; pass the effective configuration into `Analysis` so metadata reflects paths, grouping, exclusions, and thresholds; and extend `PackageMetrics.analyze` in `lib/package_metrics.rb` with the programmatic `config:` Hash (unknown key → `ConfigurationError`)
- [ ] T090 [US3] Emit unknown-configuration-key warnings on stderr without aborting, and keep `report` silently ignored
- [ ] T091 [US3] Run `bundle exec rspec spec/package_metrics/configuration_spec.rb spec/package_metrics/graph/grouping spec/integration/configuration_spec.rb` and verify `examples/simple_app/.package_metrics.yml` drives a run via `bin/package-metrics analyze --config`

**Checkpoint**: All three user stories are independently functional.

---

## Phase 6: Polish & Cross-Cutting Concerns

**Purpose**: Documentation, packaging, performance evidence, and the constitution's quality gates.

- [ ] T092 [P] Update `README.md` for this delivery: terminal summary as default output, JSON/CSV/exit codes, configuration reference, programmatic API, the documented static-analysis limitations (`send`, `const_get`, `method_missing`, conditional autoload, external constants, dynamic/ambiguous loads, coarse `require_all`), and a **§Performance** section for the benchmark evidence. Keep HTML documented as a future frontend feature with the maintainer-approved deferral.
- [ ] T093 [P] Create `spec/benchmarks/analysis_benchmark.rb` with `benchmark-ips` over a synthetic 1,000-file project (generated in a `Dir.mktmpdir`, not committed) measuring **parser, graph, metrics, and export stages separately plus end to end**, excluded from the default suite
- [ ] T094 Run the benchmark from T093 and record the baseline and final measurements in `README.md` §Performance against the SC-006 target (1,000 files < 60 s)
- [ ] T095 Build and smoke-test the packaged gem: `gem build package-metrics.gemspec`, install the resulting `.gem` into a temporary `GEM_HOME`, and verify `package-metrics --version` and a summary run over `examples/simple_app/lib` work offline (SC-002)
- [ ] T096 Run `bundle exec rubocop` and refactor until there are zero offenses, keeping methods small and names intention-revealing (use the `clean-code` skill)
- [ ] T097 Run the full quality gates through Docker Compose (`bundle exec rspec`, `bundle exec rubocop`, and the example analysis with `--format json --output -`) and update `.github/workflows/ci.yml` with the example-analysis step, confirming it uses the same image and the same commands (local/CI parity)
- [ ] T098 Execute the quickstart.md walkthrough end to end (summary, JSON, CSV, gate, config, thresholds, API, edge cases) and fix any divergence from the contracts
- [ ] T099 Verify determinism: run the JSON export twice over `examples/simple_app/lib` and over a fixture, and diff the outputs byte for byte
- [ ] T100 Perform the Definition of Done review from `AGENT.md` §14 and confirm the Constitution Check in `plan.md` still holds (only the recorded Principle VI deferral, Complexity Tracking approved)

---

## Dependencies & Execution Order

### Phase Dependencies

- **Setup (Phase 1)**: no dependencies; can start immediately.
- **Foundational (Phase 2)**: depends on Setup; **blocks every user story**.
- **User Story 1 (Phase 3)**: depends on Foundational. No dependency on US2/US3.
- **User Story 2 (Phase 4)**: depends on Foundational and on US1's `AnalysisResult`/summary/CLI skeleton (it extends them); it cannot run before US1.
- **User Story 3 (Phase 5)**: depends on Foundational and US1 (analysis/CLI); it can be developed in parallel with US2 once US1 is done.
- **Polish (Phase 6)**: depends on all desired stories.

### User Story Dependencies

- **US1 (P1)**: after Foundational — independent; delivers the MVP.
- **US2 (P2)**: after US1 — extends the result contract and CLI; independently
  testable through exports, thresholds, and exit codes.
- **US3 (P3)**: after US1 — extends configuration and grouping; independently
  testable through config-only runs and precedence. Can run in parallel with US2
  (different files: `configuration.rb`, grouping strategies, config specs).

### Within Each User Story

1. Test tasks first; run them and confirm they fail.
2. Value objects / models before services and orchestration.
3. Core implementation before CLI/integration wiring.
4. Run the story's independent test at its checkpoint before moving on.

### Parallel Opportunities

- Setup: T003, T004, T005, T007, T008, T009, T010, T011 are parallel; T001→T002
  and T005→T006 are ordered.
- Foundational: T013–T019 and T024–T027 are mostly parallel across distinct
  files; T020→T021→T022→T023 edit `visitor.rb` and must be sequential.
- US1: all test tasks T028–T044 touch distinct spec files and can be written in
  parallel; calculators T049–T054 are parallel; report value objects T057–T059
  are parallel.
- US2: exporter specs/implementations (T066–T068, T074–T075) are parallel across
  distinct files; CLI edits (T070, T076, T077) are sequential.
- US3: T080–T083 and T085–T087 are parallel across distinct files; builder/CLI
  wiring (T088, T089) is sequential.
- Polish: T092 and T093 are parallel.

---

## Parallel Example: User Story 1

```bash
# Write the independent specs together (distinct files):
Task: "Create spec/package_metrics/graph/namespace_resolver_spec.rb"
Task: "Create spec/package_metrics/graph/dependency_graph_spec.rb"
Task: "Create spec/package_metrics/metrics/abstractness_spec.rb"
Task: "Create spec/package_metrics/metrics/instability_spec.rb"
Task: "Create spec/package_metrics/report/summary_spec.rb"

# Then implement independent calculators together:
Task: "Implement lib/package_metrics/metrics/afferent_coupling.rb"
Task: "Implement lib/package_metrics/metrics/efferent_coupling.rb"
Task: "Implement lib/package_metrics/metrics/instability.rb"
Task: "Implement lib/package_metrics/metrics/distance.rb"
Task: "Implement lib/package_metrics/metrics/zone.rb"
```

---

## Implementation Strategy

### MVP First (User Story 1 Only)

1. Complete Phase 1 (Setup).
2. Complete Phase 2 (Foundational) — this unblocks everything.
3. Complete Phase 3 (US1).
4. **STOP and VALIDATE**: run the US1 independent test over the fixtures and
   `examples/simple_app/lib`.
5. Demo the terminal summary and the Ruby API.

### Incremental Delivery

1. Setup + Foundational → parser pipeline ready.
2. US1 → terminal summary and API (MVP).
3. US2 → JSON/CSV exports, threshold reporting, CI gate.
4. US3 → configuration file, exclusions, alternate grouping, precedence.
5. Polish → README, packaging, benchmark evidence, RuboCop, Docker/CI gates, quickstart.

### Parallel Team Strategy

After Foundational and US1:

- Developer A: US2 (exporters, thresholds, CLI exit codes).
- Developer B: US3 (configuration, grouping strategies, precedence).
- Merge at the CLI layer sequentially (T076/T077 before T089) to avoid conflicts
  in `lib/package_metrics/cli.rb`.

---

## Notes

- `[P]` means distinct files and no dependency on an incomplete task.
- Every task produces a single logical change suitable for one Conventional
  Commit.
- HTML/ERB generation is intentionally absent in this delivery: the maintainer
  approved the Principle VI deferral on 2026-12-14; it is recorded in
  `plan.md` Complexity Tracking and `spec.md` Clarifications.
- `Ca`/`Ce` thresholds are informational; only `--fail-above-distance` changes
  the exit code.
- The root JSON key for per-package threshold results is `threshold_statuses`;
  `analysis.thresholds` remains the effective configuration object.
- Golden files, hand-calculated metric specs, and fixture integration tests are
  the determinism safety net (SC-004, SC-008).
- Stop at each checkpoint to validate the story independently before continuing.
