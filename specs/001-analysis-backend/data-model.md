# Data Model — Architectural Analysis Backend

**Feature**: `001-analysis-backend` | **Date**: 2026-12-14

All domain objects are **immutable** after construction (frozen). Code
identifiers and user-visible names are in English. No entity contains a
timestamp or absolute path, preserving determinism (FR-018 / SC-004).

## Relationship overview

```text
AnalysisConfiguration ──► AnalysisScope ──► SourceFile ──► AnalyzedFile
                                                    │            │
                                                    │            ├── TypeDefinition ──► MethodDefinition
                                                    │            ├── Reference
                                                    │            └── LoadDirective
                                                    ▼
                                              TypeRegistry ──► NamespaceResolver
                                                    │
                                                    ▼
                                              PackageBuilder ──► DependencyGraph ──► Package
                                                    │                                  │
                                                    └──────────────► Metrics ◄─────────┘
                                                                        │
                                                                        ▼
                                                                  AnalysisResult
                                                                  ├── Overview
                                                                  ├── Ranking
                                                                  ├── ThresholdStatus
                                                                  └── SkippedFile
```

## 1. AnalysisConfiguration

Effective configuration after merging defaults, file, and CLI.

| Field | Type | Required | Rule |
|---|---|---|---|
| `paths` | `Array<String>` | yes (CLI or config) | paths relative to the working directory; not empty |
| `excludes` | `Array<String>` | no | globs applied to relative paths; default `[]` |
| `grouping` | `:namespace \| :file \| :class` | no | default `:namespace` |
| `thresholds` | `Thresholds` | no | effective thresholds |
| `output` | `String \| nil` | no | export destination; `nil` = CLI default |
| `format` | `:summary \| :json \| :csv` | no | default `:summary` |
| `fail_above_distance` | `Float \| nil` | no | CI gate; `nil` = disabled |
| `config_path` | `String \| nil` | no | path of the loaded file |

**Validation**: `paths` cannot be empty; `grouping` belongs to the enum;
`distance` in `[0.0, 1.0]`; `afferent` and `efferent` integers `>= 0`; `output`
not empty when present. Validation errors raise
`PackageMetrics::ConfigurationError` (CLI: code 2).

## 2. Thresholds

| Field | Type | Default | Semantics |
|---|---|---|---|
| `distance` | `Float \| nil` | `nil` | warns when `D > distance` |
| `afferent` | `Integer \| nil` | `nil` | warns when `Ca > afferent` |
| `efferent` | `Integer \| nil` | `nil` | warns when `Ce > efferent` |

`nil` means "threshold not configured". `fail_above_distance` is separate because
it is the only one that changes the exit code.

## 3. AnalysisScope and SourceFile

**AnalysisScope**: `root` (working directory), `paths`, `excludes`, and the
sorted list of discovered `SourceFile`s.

**SourceFile**: `absolute_path` (internal, never serialized), `relative_path`
(POSIX, relative to `root`), `status` (`:pending`, `:analyzed`, `:skipped`),
`skip_reason` (`nil`, `:read_error`, `:encoding_error`, `:syntax_error`),
`error_message` (`nil` or a short message without an absolute path).

**Rules**:
- Discovery via `**/*.rb` under each path, deduplicated by absolute path.
- Exclusions applied to `relative_path` before reading.
- Sorting by `relative_path` guarantees determinism.
- A file can only end in `:analyzed` or `:skipped`; `:pending` is transient.

## 4. AnalyzedFile (compact record)

Produced by a single Prism parse; it replaces the AST after extraction.

| Field | Type | Rule |
|---|---|---|
| `relative_path` | `String` | relative POSIX path |
| `types` | `Array<TypeDefinition>` | types declared in the file |
| `methods` | `Array<MethodDefinition>` | methods associated with the current type |
| `references` | `Array<Reference>` | constant references |
| `load_directives` | `Array<LoadDirective>` | `require`/`require_relative`/`require_all` calls |
| `skip_reason` / `error_message` | `nil \| Symbol` / `String` | filled when the file is skipped |

## 5. TypeDefinition

| Field | Type | Rule |
|---|---|---|
| `qualified_name` | `String \| nil` | FQN; `nil` for anonymous types |
| `synthetic_id` | `String` | stable for anonymous types (`path:line:counter`) |
| `kind` | `:class \| :module` | modules are abstract |
| `namespace` | `String` | namespace directly containing the type (`""` for root) |
| `file_path` | `String` | relative path |
| `line` | `Integer` | declaration line |
| `abstract` | `Boolean` | computed by the method rules |
| `abstract_instance_methods` | `Integer` | count |
| `concrete_public_instance_methods` | `Integer` | count |

**Identity rules**:
- Types with a `qualified_name` are unique by FQN; reopenings in the same or
  other files are aggregated in the `TypeRegistry`.
- Anonymous types receive a `synthetic_id` and count individually in the package.
- `Foo = Struct.new(...)` and `Foo = Class.new` produce `kind = :class` and
  `qualified_name = "Foo"`.
- `module Foo::Bar` contributes to the namespace `Foo::Bar`; the namespace is the
  full name of the declaration.
- A type declared at the root has `namespace = ""` and belongs to the `(root)`
  package under namespace grouping.

## 6. MethodDefinition

| Field | Type | Rule |
|---|---|---|
| `name` | `String` | method name |
| `kind` | `:instance \| :class` | `def self.x`, `def Foo.x`, and `class << self` = class |
| `visibility` | `:public \| :private \| :protected` | default `:public`; `private`/`protected` change the following default |
| `abstract` | `Boolean` | body composed only of `raise`/`fail NotImplementedError` |
| `owner_qualified_name` | `String` | FQN of the type declaring the method |
| `file_path` / `line` | `String` / `Integer` | location |

**Rules**:
- `attr_reader`/`attr_writer`/`attr_accessor` generate concrete public methods.
- `define_method` and `method_missing` are not analyzed (documented limitation).
- Class methods never make the class abstract or concrete for the purpose of
  `A`.
- An abstract instance method is detected regardless of visibility; the class is
  abstract only if there is **no** concrete public instance method.

## 7. Reference

| Field | Type | Rule |
|---|---|---|
| `raw_name` | `String` | name as written (`Foo::Bar`, `::Foo`, `Bar`) |
| `absolute` | `Boolean` | starts with `::` |
| `lexical_nesting` | `Array<String>` | nesting at the reference point, innermost to outermost |
| `source_namespace` | `String` | namespace of the type/method containing the reference |
| `file_path` / `line` | `String` / `Integer` | location |

Resolution turns a `Reference` into a package edge; unresolved references are
discarded as external.

## 7.1 LoadDirective

| Field | Type | Rule |
|---|---|---|
| `kind` | `:require \| :require_relative \| :require_all` | call form |
| `raw_path` | `String \| nil` | path as written; `nil` for dynamic arguments |
| `resolution` | `:exact \| :suffix \| :directory \| :unresolved \| :dynamic` | how the target was resolved |
| `resolved_paths` | `Array<String>` | in-scope relative paths; empty when unresolved |
| `file_path` / `line` | `String` / `Integer` | location |

**Resolution rules**:
- `require_relative`: resolve against the requiring file's directory (`exact`).
- `require`: try an exact match under the analysis roots; otherwise accept a
  unique suffix match; ambiguous targets are `unresolved`.
- `require_all`: resolve the directory (requiring file's directory first, then
  analysis roots) and collect every in-scope `.rb` file (`directory`).
- Dynamic arguments (`require expr`, interpolated strings) are `dynamic` and
  ignored.
- Edges go from every package defined in the requiring file to every package
  defined in each resolved file; self-edges are excluded. A file with no type
  definitions contributes no load edges.
- Multiple directives to the same package collapse into one edge because `Ca` and
  `Ce` count distinct packages.

## 8. Package

Immutable domain object.

| Field | Type | Rule |
|---|---|---|
| `name` | `String` | unique in the result; `(root)` for the root |
| `type_count` | `Integer` | `>= 1` |
| `abstract_type_count` | `Integer` | `0..type_count` |
| `afferent_coupling` (`Ca`) | `Integer` | `>= 0`; distinct packages |
| `efferent_coupling` (`Ce`) | `Integer` | `>= 0`; distinct packages |
| `abstractness` (`A`) | `Float` | `0.0..1.0`, 4 decimal places |
| `instability` (`I`) | `Float` | `0.0..1.0`, 4 decimal places |
| `distance` (`D`) | `Float` | `0.0..1.0`, 4 decimal places |
| `zone` | `:pain \| :uselessness \| :adequate` | rule from section 9 |
| `dependencies` | `Array<String>` | package names, sorted |
| `dependents` | `Array<String>` | package names, sorted |

**Invariants**:
- `abstractness == abstract_type_count.fdiv(type_count)` (within rounding).
- `instability == 0.0` when `afferent_coupling + efferent_coupling == 0`;
  otherwise `efferent_coupling.fdiv(afferent_coupling + efferent_coupling)`.
- `distance == (A + I - 1).abs`.
- `dependencies` and `dependents` never contain the package itself.
- Every name in `dependencies` appears in the target package's `dependents` (and
  vice versa).

## 9. Zone rule

Domain constants `ZONE_DISTANCE_THRESHOLD = 0.7` and `ZONE_MIDPOINT = 0.5`.

| Condition | Zone |
|---|---|
| `distance >= 0.7 && abstractness < 0.5 && instability < 0.5` | `:pain` |
| `distance >= 0.7 && abstractness >= 0.5 && instability >= 0.5` | `:uselessness` |
| otherwise | `:adequate` |

## 10. Dependency and DependencyGraph

**Dependency**: `source` (package name), `target` (package name), `origin`
(`:constant` or `:load`), with `source != target`. Multiple origins between the
same pair collapse into one edge.

**DependencyGraph**:
- `packages`: ordered map `name → Package`.
- `edges`: `Set<Dependency>` without duplicates.
- `dependencies_of(name)` and `dependents_of(name)` queries in amortized `O(1)`.
- Construction and traversal in `O(V + E)`.

## 11. ThresholdStatus

| Field | Type | Rule |
|---|---|---|
| `package_name` | `String` | evaluated package |
| `metric` | `:distance \| :afferent \| :efferent` | evaluated metric |
| `limit` | `Float \| Integer \| nil` | effective threshold |
| `value` | `Float \| Integer` | package value |
| `status` | `:ok \| :exceeded \| :not_configured` | `exceeded` when `value > limit` |

The statuses appear in JSON/CSV and in the `--thresholds` output. Only
`:distance` with `fail_above_distance` active can drive the process to exit
code 1.

## 12. SkippedFile

| Field | Type | Rule |
|---|---|---|
| `path` | `String` | relative POSIX path |
| `reason` | `:read_error \| :encoding_error \| :syntax_error` | stable reason |
| `message` | `String` | short message, without an absolute path |

## 13. AnalysisResult

Data contract (FR-010) consumed by the summary, exporters, and future frontend.

| Field | Type | Rule |
|---|---|---|
| `schema_version` | `String` | `"1.0"` in this feature |
| `tool_version` | `String` | `PackageMetrics::VERSION` |
| `metadata` | `Metadata` | `paths`, `grouping`, `excludes`, `thresholds`, `fail_above_distance` |
| `overview` | `Overview` | totals and averages |
| `packages` | `Array<Package>` | sorted by `name` |
| `ranking` | `Array<String>` | names sorted by `D` desc, `(Ca + Ce)` desc, `name` asc |
| `skipped_files` | `Array<SkippedFile>` | sorted by `path` |
| `threshold_statuses` | `Array<ThresholdStatus>` | per package and configured metric |

**Overview**:
- `package_count`
- `average_distance` (average `D`, 4 decimal places; `0.0` when there are no
  packages)
- `packages_above_distance` (using the effective distance threshold; `0` when
  not configured)
- `skipped_file_count`
- `zone_counts` (`pain`, `uselessness`, `adequate`)

**Invariants**:
- `packages` is the single source of metrics; `ranking` only references names.
- No field depends on the environment.
- `metadata.paths` preserves the provided (relative) paths, not absolute ones.
- Packages, lists, and skipped files are always sorted stably.

## 14. Serialization

[contracts/report-data.md](./contracts/report-data.md) is the **normative**
serialization contract; section 13 summarizes the same fields for the data model.
If the two ever diverge, the contract wins and this document MUST be corrected.

- **JSON**: see [contracts/report-data.md](./contracts/report-data.md).
- **CSV**: one row per package; lists with `;`; UTF-8; RFC 4180 quoting.
- **Summary**: human-readable English text, derived exclusively from
  `AnalysisResult`.
- **Domain vs. serialization**: `AnalysisResult` does not know JSON/CSV; the
  exporters in the `report` layer depend on it, never the reverse.
