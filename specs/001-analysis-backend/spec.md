# Feature Specification: Architectural Analysis Backend

**Feature Branch**: `001-analysis-backend`
**Created**: 2026-12-14
**Status**: Draft
**Input**: User description: "Let's build the backend for this solution; read the constitution and readme.md"

## Clarifications

### Session 2026-12-14

- Q: How should classes that expose only class methods be classified for abstractness (A)? → A: As concrete; a class is abstract only when it declares at least one abstract instance method and no concrete public instance method.
- Q: How should nested namespaces map to packages under namespace grouping? → A: The package is the namespace that directly contains the type (e.g., `Foo::Bar` for `Foo::Bar::Baz`); namespaces without their own types do not form packages, and references count toward the package that defines the constant.
- Q: Which thresholds are part of this delivery and how do they affect the exit code? → A: Distance, Ca, and Ce are configurable and reported; only `--fail-above-distance` changes the exit code, returning `1` when any package exceeds the distance threshold.
- Q: Should `require`, `require_relative`, and `require_all` enter the graph as dependencies? → A: Yes; load directives that resolve to files in scope count from the packages defined in the requiring file toward the packages defined in the loaded file, in addition to constant references. Dynamic or unresolved loads are ignored and documented as a limitation.
- Q: How are main-sequence zones classified? → A: With `distance >= 0.7` and Martin's quadrants, using descriptive names: `abstractness < 0.5` and `instability < 0.5` = pain; `abstractness >= 0.5` and `instability >= 0.5` = uselessness; otherwise adequate.
- Q: Is HTML report generation part of this delivery? → A: No. It is deferred to the separate frontend feature that consumes the FR-010 data contract. The maintainer approved this scope decision on 2026-12-14; it is recorded as a justified Principle VI violation in `plan.md` Complexity Tracking.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Analyze a project and obtain metrics per package (Priority: P1)

As an architect or developer, I want to run the analysis over the paths of a Ruby
project and receive, for each package, afferent coupling (`Ca`), efferent
coupling (`Ce`), abstractness (`A`), instability (`I`), and distance from the
main sequence (`D`), so I can identify where the architecture needs attention.

**Why this priority**: it is the core product value. Without the analysis engine
and the five correct metrics, no downstream output (export or CI gate) is
useful.

**Independent Test**: run the analysis over an example project with known
dependencies and verify that the summary lists every package in scope with the
five metrics, dependent/dependency values, and results equal to hand-calculated
values.

**Acceptance Scenarios**:

1. **Given** a Ruby project with internal dependencies between packages,
   **When** the analysis runs over the configured paths, **Then** every package
   in scope appears with `Ca`, `Ce`, `A`, `I`, and `D`.
2. **Given** a package with no dependents and no internal dependencies, **When**
   the metrics are calculated, **Then** `I` is `0.0` and `D` is calculated
   without division by zero.
3. **Given** references to libraries external to the project, **When** the graph
   is built, **Then** those references enter neither `Ca` nor `Ce`.
4. **Given** an internal package that depends on another, **Then** each appears
   in the first package's dependency list and in the second package's dependent
   list.
5. **Given** a file that uses `require_relative` to load another internal file,
   **When** the graph is built, **Then** the packages defined in the requiring
   file depend on the packages defined in the loaded file.

---

### User Story 2 - Consume results and enforce thresholds in CI (Priority: P2)

As a quality owner, I want to obtain the analysis results as JSON and CSV and
make the run fail when an architectural threshold is violated, so I can track
trends, feed a future report, and block regressions in the pipeline.

**Why this priority**: it extends the product's reach into automation and
integration, but only makes sense after the analysis and metrics are correct.

**Independent Test**: export the analysis of an example project, compare the
values with the summary, and run the analysis with a violated threshold to
verify the exit code.

**Acceptance Scenarios**:

1. **Given** a completed analysis, **When** the export is requested, **Then**
   each package appears with the five metrics and its dependency and dependent
   lists.
2. **Given** JSON and CSV exports, **Then** both carry the same set of
   information and the same values.
3. **Given** a configured distance threshold and at least one package above it,
   **When** the analysis finishes, **Then** the command signals failure with exit
   code `1`; without a violation, the exit code is `0`.
4. **Given** the threshold-listing option, **Then** the output shows the
   configured distance, `Ca`, and `Ce` thresholds and each package's status
   against each of them.
5. **Given** the analysis result consumed programmatically, **Then** it contains
   all data needed for a report: overview, packages, main-sequence zones,
   dependencies, issue ranking, and execution metadata.

---

### User Story 3 - Configure the analysis for the project context (Priority: P3)

As a maintainer of different projects, I want to define paths, exclusions,
grouping level, and thresholds in a configuration file, so I can adapt the
analysis without repeating options on every run.

**Why this priority**: it increases adoption in projects with varied layouts, but
the earlier stories already deliver value with the product defaults.

**Independent Test**: run the analysis using only a configuration file and
confirm that paths, exclusions, grouping, and thresholds were applied; then
override one option on the command line and confirm precedence.

**Acceptance Scenarios**:

1. **Given** a valid configuration file, **When** the analysis runs without
   additional options, **Then** paths, exclusions, grouping, and thresholds are
   applied.
2. **Given** configured exclusion patterns, **Then** excluded files and packages
   do not appear in any output.
3. **Given** a grouping level different from the default, **Then** all outputs
   use the same package granularity.
4. **Given** a configuration file and a conflicting command-line option,
   **Then** the command line prevails.
5. **Given** any run, **Then** the result declares the paths, grouping,
   exclusions, and thresholds actually used.

---

### Edge Cases

- **Project with no files in scope**: the analysis ends with an empty result,
  reports that nothing was analyzed, and does not fail on its own.
- **File with a syntax error or invalid encoding**: the file is skipped with a
  warning, the analysis continues, and the result lists the skipped files and
  the reason.
- **Cyclic dependencies**: the graph is traversed without an infinite loop, and
  couplings are counted once per distinct package.
- **Same namespace spread across several files**: the files are aggregated into
  the same package.
- **Constants that do not resolve to internal packages**: they are discarded and
  enter neither `Ca` nor `Ce`.
- **Load directives (`require`, `require_relative`, `require_all`)**:
  `require_relative` resolves from the requiring file; `require` is resolved
  against the analyzed roots and, when unique, a path suffix; `require_all`
  covers every Ruby file under the resolved directory. Targets outside the
  scope, dynamic loads, and ambiguous `require` paths are ignored. `require_all`
  is a coarse dependency and may add many edges.
- **Anonymous classes, `Struct.new`, and `Class.new`**: they are associated with
  the namespace where they were defined.
- **Package with a single type**: abstractness is `0.0` or `1.0`, according to
  the defined rule, with no invalid intermediate values.
- **Exclusions that remove the entire scope**: the result is empty, with an
  explicit warning.
- **Large projects**: the analysis completes within the performance limits
  defined in the success criteria, without disproportionate memory growth.
- **Dynamic calls and metaprogramming**: they are not detected; the limitation
  is documented and does not produce an error.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The system MUST analyze one or more paths of a Ruby project
  without loading or executing the analyzed project's code.
- **FR-002**: The system MUST identify the project's packages according to the
  chosen grouping level, with namespace grouping as the default. Under namespace
  grouping, the package is the namespace that directly contains each type (for
  example, `Foo::Bar` for `Foo::Bar::Baz`); namespaces without their own types
  do not form packages.
- **FR-003**: The system MUST build a directed graph containing only
  dependencies between internal packages in the analyzed scope. Each constant
  reference counts toward the package that defines the constant; each load
  directive (`require`, `require_relative`, `require_all`) that resolves to a
  file in scope counts from each package defined in the requiring file toward
  each package defined in the loaded file. Dynamic or unresolved loads are
  ignored.
- **FR-004**: The system MUST count afferent coupling (`Ca`) and efferent
  coupling (`Ce`) by distinct packages, disregarding dependencies internal to the
  package itself.
- **FR-005**: The system MUST calculate abstractness (`A`) as
  `abstract_type_count / type_count` for the package. Modules count as abstract.
  A class counts as abstract only when it declares at least one abstract instance
  method (for example, raising `NotImplementedError`) and no concrete public
  instance method; classes with only class methods, such as service objects with
  `self.call`, count as concrete.
- **FR-006**: The system MUST calculate instability (`I`) as
  `efferent_coupling / (afferent_coupling + efferent_coupling)`, and `0.0` when
  `afferent_coupling + efferent_coupling = 0`.
- **FR-007**: The system MUST calculate distance (`D`) as
  `|abstractness + instability − 1|`.
- **FR-008**: The system MUST expose, per package, the five metrics, the
  main-sequence zone, dependencies, and dependents. Zones use
  `distance >= 0.7`: `abstractness < 0.5` and `instability < 0.5` = pain;
  `abstractness >= 0.5` and `instability >= 0.5` = uselessness; otherwise
  adequate.
- **FR-009**: The system MUST produce a readable terminal summary with the
  packages and their metrics.
- **FR-010**: The system MUST produce a complete, stable dataset for a report,
  containing the overview, sortable packages, metrics table, main-sequence
  zones, dependency details, issue ranking, execution metadata, and skipped
  files, so that a separate frontend can render the report without recalculating
  metrics.
- **FR-011**: The system MUST export results as JSON and CSV, with a stable,
  documented structure containing the same dataset as the other outputs. The
  normative structure is defined in `contracts/report-data.md`; all other
  documents summarize it.
- **FR-012**: The system MUST accept file-based configuration for paths,
  exclusions, grouping, and distance, `Ca`, and `Ce` thresholds.
- **FR-013**: The system MUST accept equivalent command-line options, with
  precedence over the configuration file.
- **FR-014**: The system MUST apply path exclusion patterns.
- **FR-015**: The system MUST allow configuring a maximum distance threshold and
  signal failure with exit code `1` when any package exceeds it. `Ca` and `Ce`
  thresholds are informational and do not change the exit code.
- **FR-016**: The system MUST allow listing the configured distance, `Ca`, and
  `Ce` thresholds and each package's status against each of them.
- **FR-017**: The result MUST declare the analyzed paths, grouping, exclusions,
  thresholds, and skipped files with their reasons.
- **FR-018**: The same input with the same configuration MUST produce
  deterministic results, with stable ordering.
- **FR-019**: When encountering an unreadable file, a syntax error, or invalid
  encoding, the system MUST continue the analysis, record the warning, and list
  the skipped file.
- **FR-020**: The system MUST provide a programmatic interface that returns the
  analysis result with packages, metrics, dependencies, and dependents, and also
  allows obtaining the generated outputs.

### Key Entities

- **Analyzed project**: the set of paths and exclusions that defines the
  analysis scope.
- **Package**: a logical grouping of types according to the chosen level; it has
  a name, the types it contains, and each type's classification as abstract or
  concrete.
- **Dependency**: a directed relationship between two distinct internal
  packages, originating from a constant reference or a resolved load directive.
- **Load directive**: a `require`, `require_relative`, or `require_all` call
  whose path resolves to an in-scope file.
- **Dependency graph**: the set of packages and internal dependencies, with
  per-package dependent and dependency queries.
- **Package metrics**: `Ca`, `Ce`, `A`, `I`, `D`, and the main-sequence zone.
- **Analysis result**: the data contract with execution metadata, overview,
  packages, issue ranking, and skipped files; it is the source for the terminal
  summary, the exports, and the future report.
- **Analysis configuration**: paths, exclusions, grouping, and distance, `Ca`,
  and `Ce` thresholds, with defined precedence between file and command line.
- **Skipped file**: a path not analyzed and the reason (read error, syntax,
  encoding, or exclusion).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: 100% of packages within scope appear in the result with the five
  metrics and the dependency and dependent lists.
- **SC-002**: A person can install the gem and run the first analysis with a
  single command and see the summary in under 5 minutes.
- **SC-003**: 100% of the values exported as JSON and CSV match those shown in
  the terminal summary and in the data contract consumed programmatically.
- **SC-004**: 100% of repeated runs with the same input and configuration produce
  identical results.
- **SC-005**: 100% of distance-threshold scenarios produce the correct exit code
  (failure when any package exceeds the threshold; success when none does), and
  the `Ca` and `Ce` thresholds are reported with status in 100% of runs.
- **SC-006**: The analysis of a project with 1,000 Ruby files completes in under
  60 seconds on a common development computer.
- **SC-007**: 100% of invalid files are handled with a warning, without
  interrupting the analysis of the others.
- **SC-008**: Metric values match the reference calculations in 100% of the
  validation scenarios with example projects.
- **SC-009**: The data contract exposes 100% of the information needed to render
  the overview, table, zones, dependency details, and ranking without a new
  analysis.

## Assumptions

- The analyzed project uses Ruby `>= 3.1`, but the tool does not depend on an
  application framework and accepts Rails projects, gems, and plain Ruby
  projects.
- The analysis is static: dynamic calls, `send`, `const_get`, `method_missing`,
  and conditional autoload are not detected.
- Libraries external to the analyzed project are ignored in the graph and
  metrics.
- Load directives with dynamic arguments (`require expr`, interpolated paths),
  targets outside the analyzed scope, and ambiguous `require` paths are not
  resolved and do not enter the graph.
- The default grouping level is namespace.
- In this delivery, the default output is the terminal summary; JSON and CSV
  exports are selected by option. HTML report generation is not part of this
  feature: a separate frontend will consume the data contract defined in FR-010.
- The default configuration file is `.package_metrics.yml` at the analyzed
  project's root.
- Command-line options prevail over the configuration file.
- The product ships with a simple Ruby example project, used for demonstration
  and end-to-end validation.
- All project artifacts and user-facing texts are written in English, following
  the README and the project constitution.
