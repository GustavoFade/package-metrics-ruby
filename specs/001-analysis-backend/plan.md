# Implementation Plan: Architectural Analysis Backend

**Branch**: `001-analysis-backend` | **Date**: 2026-12-14 | **Spec**: [spec.md](./spec.md)
**Input**: Feature specification from `/specs/001-analysis-backend/spec.md`

## Summary

Implement the backend engine of the **PackageMetrics** gem: discover and read each
Ruby file in scope exactly once, extract type definitions, constant references,
and load directives (`require`, `require_relative`, `require_all`) with Prism,
resolve namespaces, build the package dependency graph, calculate `Ca`, `Ce`,
`A`, `I`, and `D`, and expose a deterministic result in the terminal, as JSON,
and as CSV. Includes `.package_metrics.yml` configuration, command-line
precedence, invalid-file handling, and a distance-based CI gate.

HTML report generation is **not** part of this feature. The complete data
contract (FR-010) is produced here so that a separate frontend feature can
render the report without recalculating metrics.

## Technical Context

**Language/Version**: Ruby `>= 3.1`; canonical Docker image `ruby:3.3-slim`.
**Primary Dependencies**: `prism ~> 1.0` (AST). Standard library: `optparse`,
`yaml` (Psych), `json`, `csv`, `pathname`, `set`. Development: `rspec`,
`factory_bot`, `rubocop`, `rubocop-rspec`, `rake`, `benchmark-ips`, `stackprof`.
**Storage**: filesystem only — reading the analyzed code and writing JSON/CSV; no
database.
**Testing**: RSpec + FactoryBot + real Ruby project fixtures + golden files;
RuboCop with no offenses.
**Target Platform**: Ruby library + CLI; Linux/macOS; executed in Docker.
**Project Type**: Ruby gem with a command-line executable (library + CLI).
**Performance Goals**: 1,000 Ruby files in under 60 s; one read and one parse per
file; graph construction/traversal `O(V + E)`; memoized namespace resolution;
memory proportional to the analyzed code.
**Constraints**: purely static analysis (the analyzed code is not loaded or
executed); no network; external constants ignored; deterministic outputs (no
timestamps or absolute paths); Ruby `>= 3.1`.
**Scale/Scope**: projects with 1,000+ files; dozens to hundreds of packages; data
contract consumed by the CLI, integrations, and the future frontend.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status | How the plan satisfies it |
|---|---|---|---|
| I. Correct and Explainable Metrics (NON-NEGOTIABLE) | Martin's formulas, determinism, reference tests, documented limitations | **PASS** | Isolated per-metric calculators; specs with hand-calculated values; end-to-end fixtures; output without timestamps; limitations in the README |
| II. Layered Architecture | `CLI → Parser → Graph → Metrics → Report`; domain without I/O | **PASS** | Defined structure; `Analysis` orchestrates the flow; `Package`, `DependencyGraph`, and `AnalysisResult` know neither CLI, I/O, nor serialization |
| III. Clean Code, SOLID, Justified Patterns | SRP, clear names, no magic, patterns only for real variation | **PASS** | Small objects; Strategy for grouping and exporters (real variation); named constants; RuboCop |
| IV. RSpec Tests as Contract | Red-Green-Refactor, FactoryBot, real fixtures, integration | **PASS** | Per-layer spec plan; scenario fixtures; golden files; end-to-end CLI spec |
| V. Measured Performance | Single parse, `O(V+E)`, benchmark | **PASS** | Compact per-file extraction (no retained AST); memoized resolution; benchmark-ips/stackprof; 1,000 files in < 60 s target |
| VI. Self-Contained Report and ERB Frontend | Self-contained ERB HTML, deterministic data | **ACCEPTED VIOLATION (scope)** | HTML/ERB is deferred to the separate frontend feature that consumes FR-010; the deferral was approved by the maintainer on 2026-12-14 and is recorded in **Complexity Tracking**. The data contract and JSON/CSV outputs are deterministic; the frontend will apply principle VI when delivered |
| VII. Reproducible Environment with Docker | Dockerfile, Compose, example project, local/CI parity | **PASS** | `Dockerfile`, `docker-compose.yml`, `examples/simple_app/`, `Gemfile.lock`, and `.github/workflows/ci.yml` (same `ruby:3.3-slim` image) are part of the plan; gates run through Docker Compose locally and in CI |

**Result**: one justified violation (Principle VI, HTML/ERB deferral) is recorded
in **Complexity Tracking** with maintainer approval. No other violations.

### Post-design re-evaluation (Phase 1)

After defining `data-model.md` and the contracts, all gates remain **PASS**
except the accepted Principle VI deferral recorded in **Complexity Tracking**:

- The model keeps the domain immutable and independent of serialization;
  exporters are separate objects in the `report` layer.
- The data contract includes no timestamps, absolute paths, or unstable
  ordering.
- Namespace resolution and abstractness follow exactly the spec clarifications
  (immediate namespace; abstract modules; a class is abstract only with an
  abstract instance method and no concrete public method).
- No speculative abstraction was added; `Strategy` is used only for the real
  variation points (grouping and export format).
- The HTML/ERB deferral remains the only accepted violation; it is recorded in
  **Complexity Tracking** and reflected in the spec clarifications.
- CI runs the same `ruby:3.3-slim` image as the local Docker environment, so the
  local/CI parity requirement of Principle VII is verifiable.

## Project Structure

### Documentation (this feature)

```text
specs/001-analysis-backend/
├── plan.md              # This file
├── research.md          # Phase 0 decisions
├── data-model.md        # Entities, invariants, and serialization
├── quickstart.md        # How to validate via Docker
├── contracts/           # Public contracts
│   ├── public-api.md
│   ├── cli.md
│   ├── configuration.md
│   └── report-data.md
└── tasks.md             # Phase 2 (/speckit-tasks — not created here)
```

### Source Code (repository root)

```text
bin/package-metrics                    # CLI executable
lib/package_metrics.rb                 # public API: PackageMetrics.analyze
lib/package_metrics/
├── version.rb
├── cli.rb                             # argument parsing, exit codes
├── configuration.rb                   # YAML + precedence CLI > config > defaults
├── errors.rb                          # Error, ConfigurationError, PathError, AnalysisError
├── analysis.rb                        # orchestration parser → graph → metrics → report
├── parser/
│   ├── file_discovery.rb              # glob, exclusions, deduplication, sorting
│   ├── source_file.rb                 # single read and encoding
│   ├── visitor.rb                     # Prism::Visitor: types, methods, references, loads
│   ├── type_definition.rb             # declared type (class/module/anonymous)
│   ├── method_definition.rb           # instance/class, visibility, abstraction
│   ├── reference.rb                   # constant reference + lexical nesting
│   ├── load_directive.rb              # require, require_relative, require_all
│   └── analyzed_file.rb               # compact record of a parsed file
├── graph/
│   ├── type_registry.rb               # FQN → TypeDefinition (reopening merge)
│   ├── namespace_resolver.rb          # lexical nesting → FQN; memoization
│   ├── load_target_resolver.rb        # require path → internal file/packages
│   ├── package_builder.rb             # grouping strategy selection
│   ├── grouping/
│   │   ├── namespace_grouping.rb      # default: immediate namespace
│   │   ├── file_grouping.rb           # package = relative file path
│   │   └── class_grouping.rb          # package = qualified type name
│   ├── package.rb                     # immutable domain object
│   ├── dependency.rb                  # source → target edge
│   └── dependency_graph.rb            # Ca/Ce by distinct packages, O(V+E)
├── metrics/
│   ├── calculator.rb                  # common calculator contract
│   ├── abstractness.rb                # abstractness = abstract / total
│   ├── afferent_coupling.rb           # afferent_coupling (Ca)
│   ├── efferent_coupling.rb           # efferent_coupling (Ce)
│   ├── instability.rb                 # efferent / (afferent + efferent), zero guard
│   ├── distance.rb                    # |abstractness + instability - 1|
│   └── zone.rb                        # pain / uselessness / adequate
└── report/
    ├── analysis_result.rb             # immutable data contract (FR-010)
    ├── overview.rb                    # totals, average D, per-zone counts
    ├── ranking.rb                     # deterministic issue ordering
    ├── threshold_status.rb            # distance/afferent/efferent: ok|exceeded|n/a
    ├── skipped_file.rb                # relative path + reason
    ├── summary.rb                     # human-readable terminal summary
    ├── json_exporter.rb               # stable JSON
    └── csv_exporter.rb                # stable CSV (RFC 4180)

examples/simple_app/                   # example Ruby project (Constitution VII)
package-metrics.gemspec
Gemfile
Gemfile.lock
Rakefile
.rubocop.yml
.rspec
Dockerfile
docker-compose.yml
.github/workflows/ci.yml               # same image and gates as Docker Compose

spec/
├── spec_helper.rb
├── support/
├── factories/                         # :package, :dependency_graph, :analysis_result,
│                                      # :type_definition, :reference
├── fixtures/
│   ├── projects/
│   │   ├── clean_layers/              # layers with known dependencies
│   │   ├── cyclic_dependencies/       # A ↔ B
│   │   ├── god_package/               # high Ca/Ce
│   │   ├── abstractness/              # modules, abstract classes, self.call
│   │   ├── multi_file_namespace/      # same namespace across several files
│   │   ├── external_constants/        # references to external gems
│   │   └── invalid_files/             # invalid syntax and invalid encoding
│   └── expected/
│       ├── clean_layers.json          # golden file
│       └── clean_layers.csv           # golden file
├── package_metrics/
│   ├── parser/...
│   ├── graph/...
│   ├── metrics/...
│   ├── report/...
│   ├── configuration_spec.rb
│   ├── analysis_spec.rb
│   └── cli_spec.rb
├── integration/cli_end_to_end_spec.rb
└── benchmarks/analysis_benchmark.rb   # outside the default suite
```

**Structure Decision**: a single project in the Ruby gem format (`lib/` +
`spec/`), without `src/` or `tests/`. The structure follows `AGENT.md` and the
constitution's layer order. Domain objects live in `graph/` (`Package`,
`DependencyGraph`) and `report/` (`AnalysisResult`), with no dependency on CLI,
I/O, or serialization. `Analysis` is the application service orchestrating the
flow; `CLI` only translates arguments and results.

## Phases and Artifacts

### Phase 0 — Research

Decisions recorded in [research.md](./research.md), including: Prism and single
read; constant resolution by lexical nesting; load directives (`require`,
`require_relative`, `require_all`); abstractness in Ruby; groupings; metrics and
rounding; zones; deterministic contract; configuration and precedence; export
formats; exit codes; invalid-file handling; performance; gemspec; Docker; testing
strategy; security. No `NEEDS CLARIFICATION` remains.

### Phase 1 — Design & Contracts

- [data-model.md](./data-model.md): entities, fields, relationships, invariants,
  and serialization rules.
- [contracts/public-api.md](./contracts/public-api.md): programmatic Ruby API.
- [contracts/cli.md](./contracts/cli.md): commands, options, streams, and exit
  codes.
- [contracts/configuration.md](./contracts/configuration.md): `.package_metrics.yml`
  schema and precedence.
- [contracts/report-data.md](./contracts/report-data.md): JSON schema, CSV
  columns, and terminal summary.
- [quickstart.md](./quickstart.md): validation via Docker Compose.

### Phase 2 — Tasks

The decomposition into executable tasks will be generated by `/speckit-tasks`
and written to `tasks.md`. The plan ends here.

Implementation MUST:

- update the README for this delivery's scope (summary as the default output,
  JSON/CSV, new threshold options) and keep HTML documented as a future frontend
  feature;
- record benchmark evidence per stage (parser, graph, metrics, and export) and
  end to end against the 1,000 files in < 60 s target. This is a greenfield
  delivery, so the baseline is the first measured run of this feature, recorded
  in `README.md` §Performance before any optimization;
- keep the JSON/CSV golden files and the CLI integration test up to date;
- cover `require`, `require_relative`, and `require_all` with fixtures, including
  external targets, ambiguous paths, and ignored dynamic loads.

## Complexity Tracking

> **Fill ONLY if Constitution Check has violations that must be justified**

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| **VI. Self-Contained Report and ERB Frontend** — HTML/ERB deferral | The backend must ship first: the metrics engine and the FR-010 data contract are the product value, and the frontend feature will consume that contract. The maintainer explicitly approved the deferral on 2026-12-14 (recorded in spec Clarifications). | Generating a minimal ERB report now would freeze the UI/schema without real frontend requirements, add escaping/golden-test scope to this delivery, and still be replaced by the separate frontend feature. Deferring avoids speculative work (YAGNI) while keeping the data contract ready for principle VI. |
