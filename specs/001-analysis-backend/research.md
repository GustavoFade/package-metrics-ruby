# Research — Architectural Analysis Backend

**Feature**: `001-analysis-backend` | **Date**: 2026-12-14

No `NEEDS CLARIFICATION` remains. The four product decisions were resolved in
the spec on 2026-12-14 (abstractness of classes with only class methods;
immediate namespace; configurable thresholds with failure only on distance; and
`require`/`require_relative`/`require_all` as dependency sources). This document
records the technical decisions that support the plan.

---

## 1. Ruby code parser

**Decision**: use the **Prism** gem (`~> 1.0`) as the official parser, with a
custom `Prism::Visitor` that extracts types, methods, constant references, and
load directives.

**Rationale**: it is the choice already documented in the README, has a faithful
AST and stable APIs for `ConstantReadNode`, `ConstantPathNode`, `ClassNode`,
`ModuleNode`, `DefNode`, and `ConstantWriteNode`; it does not execute the
analyzed code and is fast enough for 1,000+ files.

**Alternatives considered**:
- **Ripper** (stdlib): stable, but its AST is harder to traverse and does not
  preserve location as ergonomically.
- **parser gem** (whitequark): mature, but adds a larger dependency and is not
  the product's documented choice.
- **Regular expressions**: rejected because they cannot distinguish constants
  from strings, comments, methods, and lexical nesting.

---

## 2. Single read and parse per file

**Decision**: read each file once with explicit encoding handling, call
`Prism.parse(source, filepath: path)`, and convert the result into a compact
record (`AnalyzedFile`) with types, methods, constant references, and load
directives. The AST and file contents are discarded immediately afterward.

**Rationale**: the constitution requires at most one read and one parse per file.
Retaining all ASTs simultaneously would raise memory unnecessarily in projects
with thousands of files.

**Alternatives considered**:
- **Second AST pass** after building the global type registry: better for
  resolving references, but would violate the single parse or require retaining
  ASTs.
- **Retaining every file's source**: memory proportional to total size, not to
  what is needed.

**Implementation note**: constant-reference and load-directive resolution happen
in a second pass over the compact records (`AnalyzedFile`), not over the AST.

---

## 3. Constant and namespace resolution

**Decision**: maintain a lexical nesting stack during the visit. For a relative
reference, try the full name from the innermost namespace outward and, finally,
the root. For paths such as `A::B::C`, use the longest defined prefix that
matches an internal type; if nothing resolves, the reference is external and is
ignored. Absolute references (`::A`) start at the root. The result is memoized
per analysis.

**Rationale**: reproduces the essence of `Module.nesting` without executing code,
covers reopened namespaces, and prevents gem constants from polluting the graph.

**Alternatives considered**:
- **Runtime introspection** (`Object.const_get`): rejected because it would
  execute the analyzed code, violating FR-001.
- **Last segment name only** (`Baz`): produces false positives across different
  namespaces.
- **Resolving inheritance and ancestors**: would require loading the project;
  documented as a static limitation.

---

## 4. Abstractness in Ruby (A)

**Decision**: apply the rule clarified in the spec:

- **Modules** count as abstract.
- **Classes** count as abstract only when they declare at least one abstract
  instance method (a body that only raises `NotImplementedError`, including
  `raise NotImplementedError.new(...)` and `fail NotImplementedError`) and
  **no** concrete public instance method.
- Classes with only class methods (e.g., `self.call`) are **concrete**.
- Classes reopened across several files are aggregated by qualified name; the
  concrete rule prevails if any file declares a concrete method.
- `attr_reader`, `attr_writer`, and `attr_accessor` count as concrete methods.
- Dynamic `define_method` and `method_missing` are not detected (documented
  limitation).

**Rationale**: it is deterministic, purely static, and avoids inflating `A` with
the service objects common in Ruby, which expose only class methods.

**Alternatives considered**:
- Treating every class without instance methods as abstract: would classify
  service objects as abstract.
- Inferring abstractness from usage (never instantiated): would couple the
  metric to project behavior and create false positives.

---

## 5. Package grouping

**Decision**:

- `namespace` (default): the package is the namespace that directly contains the
  type. `Foo::Bar::Baz` (class) belongs to `Foo::Bar`; `module Foo::Bar`
  containing types is package `Foo::Bar`. Namespaces without their own types do
  not form packages. Types at the root form the synthetic package `(root)`.
- `file`: the package is the file's relative path from the analysis root, with
  `/` separators (e.g., `lib/foo/bar.rb`).
- `class`: the package is the type's qualified name (e.g., `Foo::Bar::Baz`);
  anonymous types receive a stable synthetic identifier per file/line.

**Rationale**: satisfies the spec clarification and keeps one consistent
granularity across all outputs.

**Alternatives considered**:
- Outermost namespace or every hierarchical level: would lose granularity or
  inflate the graph, as discussed in the clarification.

---

## 6. Graph and couplings

**Decision**: build a set of `(source_package, target_package)` edges with
`source != target`, originating from resolved constant references and resolved
load directives. `Ce(p)` is the number of distinct target packages of edges from
`p`; `Ca(p)` is the number of distinct source packages of edges into `p`.
Dependency and dependent lists are sorted alphabetically.

**Rationale**: satisfies FR-004, is `O(V + E)`, and does not depend on file
order.

**Alternatives considered**:
- Counting references (not distinct packages): would violate Martin's
  definition.
- Materializing an adjacency matrix: unnecessary quadratic memory.

---

## 7. Formulas, rounding, and zones

**Decision**:

- `abstractness (A) = abstract_type_count / type_count`; packages always have
  at least one type.
- `instability (I) = efferent_coupling / (afferent_coupling + efferent_coupling)`;
  `0.0` when `afferent_coupling + efferent_coupling = 0`.
- `distance (D) = |abstractness + instability - 1|`.
- Internal calculations in floating point; **display/export with 4 decimal
  places** (`round(4)`), including the average of `distance`.
- Zone (domain constants `ZONE_DISTANCE_THRESHOLD = 0.7` and
  `ZONE_MIDPOINT = 0.5`):
  - `pain` when `distance >= 0.7 && abstractness < 0.5 && instability < 0.5`;
  - `uselessness` when `distance >= 0.7 && abstractness >= 0.5 &&
    instability >= 0.5`;
  - `adequate` otherwise.

**Rationale**: 4 decimal places preserve enough precision for comparison and
golden files without floating-point noise. The zones use the same illustrative
README threshold (0.7) and Martin's corners, avoiding classifying packages close
to the main sequence as problematic.

**Alternatives considered**:
- Zones by pure quadrant: would mark packages close to the line as pain/
  uselessness.
- Configurable zone threshold: no concrete need in this feature (YAGNI); it can
  be added later without breaking the contract.

---

## 8. Deterministic data contract

**Decision**: the result (`AnalysisResult`) contains `schema_version`,
`tool_version`, analysis metadata, overview, packages sorted by name, sorted
ranking, skipped files, and threshold statuses. It does **not** include a
timestamp, absolute path, filesystem order, or any environment-dependent value.

**Rationale**: SC-004 requires identical results for the same input and
configuration. Absolute paths and times would break golden files and diffs.

**Alternatives considered**:
- Including `generated_at`: useful for auditing, but incompatible with
  determinism; it can be added as an explicit option in the future.
- Sorting packages by discovery order: unstable across filesystems.

---

## 9. Configuration and precedence

**Decision**:

- Default file `.package_metrics.yml` in the working directory, or the path given
  by `--config`.
- Read with `YAML.safe_load` (no permitted classes and no aliases).
- Fields: `paths`, `exclude`, `grouping`, `thresholds.distance`,
  `thresholds.afferent`, `thresholds.efferent`. The `report` key is accepted and
  ignored in this feature (reserved for the frontend); other unknown keys
  produce a warning on `stderr` and are ignored.
- Precedence: **CLI > file > defaults**. Positional paths replace `paths`;
  `--exclude` is additive to the file's excludes; `--grouping` and thresholds
  replace the file's values.
- Paths and exclusions are resolved from the current working directory; excludes
  use `File.fnmatch` with `FNM_PATHNAME` and `FNM_EXTGLOB` on relative paths.

**Rationale**: predictable, safe, and compatible with the README example, even
when it contains the `report` section.

**Alternatives considered**:
- Config relative to the file's directory: more complex and divergent from the
  README commands, which are run at the project root.
- Rejecting unknown keys: would break README configurations that contain
  `report`.

---

## 10. JSON and CSV exports

**Decision**:

- **JSON**: object with `schema_version` (`"1.0"`), `tool_version`, `analysis`,
  `overview`, `packages`, `ranking` (package names), and `skipped_files`.
- **CSV**: header
  `package,type_count,abstract_type_count,afferent_coupling,efferent_coupling,abstractness,instability,distance,zone,dependencies,dependents,distance_status,afferent_status,efferent_status`.
  Lists separated by `;` and sorted; stdlib `CSV` with RFC 4180 quoting.
- Both derive from the same `AnalysisResult` and use the same rounding.
- `--output -` writes to `stdout`; without `--output`, exports go to
  `tmp/package_metrics/report.<format>`.

**Rationale**: satisfies FR-010/FR-011, keeps a single source of truth, and
allows consumption by scripts, spreadsheets, and the future frontend.

**Alternatives considered**:
- JSON only: the README promises CSV, and spreadsheets are a real consumer.
- CSV with lists separated by commas: ambiguous with CSV itself.

---

## 11. CLI and exit codes

**Decision**: `analyze` subcommand with the stdlib `OptionParser`.

- `--format json|csv`; omitted = terminal summary. `html` is rejected with error
  2 in this feature.
- `--output FILE` (`-` = stdout).
- `--grouping namespace|file|class`.
- `--exclude GLOB` (repeatable).
- `--config FILE`.
- `--fail-above-distance N`: sets the distance threshold and enables exit code
  1.
- `--threshold-distance N`, `--threshold-afferent N`, `--threshold-efferent N`:
  CLI equivalents of the file thresholds (informational status); the last two do
  not change the exit code.
- `--thresholds`: prints the effective thresholds and each package's status.
- `--version`, `--help`.

Exit codes: `0` success (including empty scope, with a warning); `1` distance
threshold violation enabled by `--fail-above-distance`; `2` usage error,
configuration error, nonexistent path, or invalid format.

**Rationale**: satisfies FR-013 to FR-016 and makes explicit that only the
distance gate changes the process result.

**Alternatives considered**:
- Failing on any configured threshold: contradicts the clarification and the
  README.
- External CLI library: unnecessary dependency for one subcommand.

---

## 12. Invalid files and empty scope

**Decision**: each file is classified as `analyzed` or `skipped` with reason
`read_error`, `encoding_error`, or `syntax_error`. Prism parse errors (first
error with line/column) and invalid encoding do not interrupt the analysis. A
nonexistent configured path is error 2; an existing path without `*.rb` produces
an empty result, a warning on `stderr`, and exit 0.

**Rationale**: satisfies FR-019 and the spec's edge cases while keeping CI
predictable.

**Alternatives considered**:
- Aborting on the first invalid file: fragile in real projects.
- Silently ignoring: would violate the transparency requirement.

---

## 13. Performance and measurement

**Decision**: one read/parse per file; compact records; memoized namespace
resolution; edges in a `Set`; `O(n log n)` sorting; benchmarks with
`benchmark-ips` and optional profiling with `stackprof`. The 1,000-file benchmark
is a script in `spec/benchmarks/` run on demand, outside the default suite.

**Rationale**: satisfies SC-006 and the constitution; the suite remains fast and
deterministic.

**Alternatives considered**:
- Benchmark in the default CI: adds minutes and machine noise; remains an
  optional job.

---

## 14. Packaging and environment

**Decision**: gem `package-metrics`, initial version `0.1.0`,
`required_ruby_version >= 3.1`, runtime dependency `prism ~> 1.0`, executable
`bin/package-metrics`, gemspec as the single source of version and dependencies.
Docker `ruby:3.3-slim` with `build-essential` for Prism's native extension;
`BUNDLE_PATH=/usr/local/bundle`; versioned `Gemfile.lock`; `docker compose run
--rm app ...` as the canonical command. Example project in `examples/simple_app/`.

**Rationale**: satisfies constitution VII and the README; a single local/CI
environment reduces divergence.

**Alternatives considered**:
- `ruby:3.1-slim`: guarantees the minimum, but loses recent improvements; 3.1
  compatibility is verified by `required_ruby_version` and future CI.
- Installing gems into the mounted volume: conflicts with the image and breaks
  layer caching.

---

## 15. Tests and golden files

**Decision**: RSpec + FactoryBot; real Ruby project fixtures for
parser/graph/metrics; JSON/CSV golden files for determinism; unit specs per
calculator and per parser rule; CLI integration via `Open3` for one end-to-end
case. No network and no order dependence. Abstractness tests cover modules,
abstract class, concrete class, service object with `self.call`, reopening,
`Struct.new`/`Class.new`, and `require`/`require_relative`/`require_all`
resolution.

**Rationale**: satisfies constitution IV and provides a safety net for the
subtlest static rules.

**Alternatives considered**:
- Unit tests only: would not validate the full flow or determinism.
- Testing against external projects: slow and nondeterministic.

## 16. File loads (`require`, `require_relative`, `require_all`)

**Decision**: load directives are first-class dependency sources, in addition to
constant references.

- `require_relative "path"`: resolve against the requiring file's directory. If
  the resulting `.rb` file is in scope, add edges from every package defined in
  the requiring file to every package defined in the loaded file (self-edges
  excluded).
- `require "path"`: normalize to `path.rb`; try an exact match under each
  analysis root (e.g., `lib/`, `app/`); if none, accept a suffix match only when
  it is unique. Ambiguous or external targets are ignored.
- `require_all "dir"`: resolve the directory (requiring file's directory first,
  then analysis roots) and add edges to every in-scope `.rb` file under it. It is
  coarse and may add many edges; documented as such.
- Dynamic arguments (`require expr`, interpolated strings) are ignored.
- Multiple directives to the same target package collapse into one edge because
  `Ca`/`Ce` count distinct packages.
- Load directives are attributed to the package(s) defined in the requiring file;
  a file without type definitions contributes no edges.

**Rationale**: Ruby projects use `require` and `require_relative` heavily, and
`require_all` is common in Rails-style codebases; counting only constant
references would undercount real load-time coupling between packages. The rules
remain static, deterministic, and never execute code.

**Alternatives considered**:
- Ignoring loads and counting only constant references: rejected because it
  undercounts real coupling between packages that load each other without
  referencing constants.
- Counting only `require_relative`: would miss many `require`-based projects.
- Resolving `$LOAD_PATH` at runtime: would require loading the project; rejected.
- Treating `require_all` as one edge to a synthetic directory package: would hide
  the real packages; rejected in favor of documenting it as a coarse dependency.

## Scope decisions inherited from the spec

- HTML/ERB is outside this feature; the frontend will consume the data contract.
- `Ca` and `Ce` thresholds are informational; only distance changes the exit
  code.
- Immediate namespace; abstract modules; abstract class per FR-005.
- `require`, `require_relative`, and `require_all` are dependency sources;
  dynamic and unresolved loads are ignored.
