# Contract — Configuration

**Feature**: `003-html-report` | **Version**: 1.1 (activates the `report` section)

Configuration lives in `.package_metrics.yml` at the working directory root or in
the file passed with `--config FILE`. It is read with `YAML.safe_load_file`
(no permitted classes, no aliases) and validated before analysis.

## Schema

```yaml
paths:
  - lib

exclude:
  - "**/spec/**"
  - "**/vendor/**"

grouping: namespace       # namespace | file | class

thresholds:
  distance: 0.7           # [0.0, 1.0]
  afferent: 20            # integer >= 0
  efferent: 20            # integer >= 0

fail_above_distance: 0.7  # optional gate; exit 1 above it

report:
  title: "Architecture — My Project"
  output: tmp/package_metrics/report.html
```

## `report` section

| Key | Type | Rule | Used by |
|---|---|---|---|
| `title` | non-empty string | Trimmed; empty or non-string is an error | `--format html` only |
| `output` | non-empty string or `-` | Destination path; `-` means stdout | `--format html` only |

- `report` itself MUST be a mapping; any other type is a `ConfigurationError`
  (exit code 2).
- Unknown keys inside `report` produce a warning on `stderr` and are ignored when
  loading a file. `report` is a file/CLI concern: programmatic hashes reject it
  (like any unknown key) with a `ConfigurationError`.
- Both keys are optional. Missing values fall back to the defaults below.
- The section is ignored by `summary`, `json`, and `csv`.

## Defaults

| Setting | Default |
|---|---|
| `report.title` | `PackageMetrics — Architecture report: <paths joined by ", ">` |
| `report.output` | `tmp/package_metrics/report.html` |

## Precedence

```text
CLI > configuration file > defaults
```

| Setting | CLI | File |
|---|---|---|
| Title | `--report-title TITLE` | `report.title` |
| Destination | `--output FILE` (all formats) | `report.output` (HTML only) |

Paths and exclusions keep their existing rules: positional `PATHS` replace
`paths`; `--exclude` is additive; `--grouping` and thresholds replace file
values; `--fail-above-distance` prevails over `thresholds.distance` and enables
the gate.

## Programmatic configuration

`PackageMetrics.analyze(paths, config: {...})` accepts the analysis keys as a
mapping. `report` is a CLI/file concern: `HtmlExporter` takes the title directly
and the CLI owns the destination, so `analyze` has no report output to configure.

```ruby
PackageMetrics.analyze("lib", config: { grouping: :file })
```

In hash mode, unknown top-level keys — including `report` — raise
`ConfigurationError` (the existing strict rule). The `report` section is accepted
only from configuration files, where unknown inner keys warn.

## Validation errors

| Situation | Message | Code |
|---|---|---|
| `report` is not a mapping | `invalid configuration: report must be a mapping` | 2 |
| `report.title` empty or non-string | `report title cannot be empty` | 2 |
| `report.output` empty or non-string | `report output cannot be empty` | 2 |
| Unknown top-level key in a file | `warning: unknown configuration key: <key>` | 0 |
| Unknown `report` key in a file | `warning: unknown report configuration key: <key>` | 0 |
| Unknown key in a programmatic hash | `unknown configuration key: <key>` | 2 (raised) |

## Example

```sh
package-metrics analyze --config .package_metrics.yml --format html
# writes tmp/package_metrics/report.html with the configured title

package-metrics analyze --config .package_metrics.yml --format html \
  --report-title "Override" --output tmp/override.html
# CLI prevails over report.title and report.output
```
