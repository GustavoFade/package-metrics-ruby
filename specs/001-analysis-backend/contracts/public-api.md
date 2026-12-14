# Contract — Public Ruby API

**Feature**: `001-analysis-backend` | **Version**: 1.0

The programmatic API is the gem's library contract. Code names and user-visible
values are in English. All returned objects are immutable.

## Input

```ruby
module PackageMetrics
  def self.analyze(paths, root: Dir.pwd, config: nil)
end
```

| Parameter | Type | Rule |
|---|---|---|
| `paths` | `String \| Pathname \| Array<String \| Pathname>` | one or more paths, relative to `root` or absolute; required |
| `root` | `String \| Pathname` | base directory for relative paths, exclusions, and serialized paths; default `Dir.pwd` |
| `config` | `nil \| Hash \| PackageMetrics::Configuration` | programmatic overrides; `nil` uses defaults |

`Hash` accepts: `grouping`, `exclude`/`excludes`, `thresholds` (`distance`,
`afferent`, `efferent`), `fail_above_distance`. Unknown keys raise
`PackageMetrics::ConfigurationError`.

**Example**:

```ruby
result = PackageMetrics.analyze("lib")
result = PackageMetrics.analyze(
  ["lib", "app"],
  config: { grouping: :namespace, thresholds: { distance: 0.7 } }
)
```

## Return — `AnalysisResult`

| Method | Return | Rule |
|---|---|---|
| `packages` | `Array<Package>` | sorted by `name` |
| `package(name)` | `Package \| nil` | exact name lookup |
| `overview` | `Overview` | totals, average, and zone counts |
| `ranking` | `Array<String>` | names by `D` desc, `(Ca + Ce)` desc, `name` asc |
| `skipped_files` | `Array<SkippedFile>` | sorted by `path` |
| `threshold_statuses` | `Array<ThresholdStatus>` | per package and configured threshold |
| `metadata` | `Metadata` | paths, grouping, exclusions, thresholds |
| `schema_version` | `String` | `"1.0"` |
| `tool_version` | `String` | gem version |

`AnalysisResult` does **not** expose `to_json`/`to_csv`: serialization belongs
to the `report` layer, preserving domain independence.

## Return — `Package`

| Method | Return | Rule |
|---|---|---|
| `name` | `String` | unique; `(root)` for types at the root |
| `type_count` | `Integer` | `>= 1` |
| `abstract_type_count` | `Integer` | `0..type_count` |
| `afferent_coupling` | `Integer` | `Ca` |
| `efferent_coupling` | `Integer` | `Ce` |
| `abstractness` | `Float` | `A`, 4 decimal places |
| `instability` | `Float` | `I`, 4 decimal places |
| `distance` | `Float` | `D`, 4 decimal places |
| `zone` | `Symbol` | `:pain`, `:uselessness`, `:adequate` |
| `dependencies` | `Array<String>` | sorted names |
| `dependents` | `Array<String>` | sorted names |

Couplings (`Ca`/`Ce`) count distinct packages and include edges from constant
references and from resolved `require`/`require_relative`/`require_all` loads.

This preserves the README example:

```ruby
report = PackageMetrics.analyze("lib")
report.packages.each do |package|
  puts format(
    "%-40s Ca=%d Ce=%d A=%.2f I=%.2f D=%.2f",
    package.name,
    package.afferent_coupling,
    package.efferent_coupling,
    package.abstractness,
    package.instability,
    package.distance
  )
end

report.packages.max_by(3, &:distance)
```

## Exporters

```ruby
PackageMetrics::Report::Summary.call(result)       # => String (terminal text)
PackageMetrics::Report::JsonExporter.call(result)  # => String (JSON "1.0")
PackageMetrics::Report::CsvExporter.call(result)   # => String (CSV RFC 4180)
```

Exporters are pure functions: same `result` ⇒ same string. They perform no file
I/O; the CLI decides where to write.

## Errors

| Class | When |
|---|---|
| `PackageMetrics::Error` | base |
| `PackageMetrics::ConfigurationError` | invalid configuration or unknown key |
| `PackageMetrics::PathError` | required path missing or nonexistent |
| `PackageMetrics::AnalysisError` | unexpected failure during analysis |

Individual invalid files do **not** raise: they appear in `skipped_files`.

## Guarantees

- Determinism: same input + same configuration ⇒ identical `AnalysisResult` and
  exports, with no timestamps or absolute paths.
- Static purity: no file from the analyzed project is loaded, evaluated, or
  executed.
- No mutable global state; concurrent calls are independent.
- No network requests.
