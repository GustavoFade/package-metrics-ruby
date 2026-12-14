# Contract — CLI

**Feature**: `003-html-report` | **Version**: 1.1 (adds the HTML format)

## Usage

```sh
package-metrics analyze [PATHS...] [options]
package-metrics analyze --config .package_metrics.yml
package-metrics --version
package-metrics --help
```

`PATHS` are interpreted relative to the working directory unless given as
absolute paths; either way they are recorded in the report exactly as provided.
If omitted, the configuration file's `paths` are used; if neither exists, it is
a usage error (code 2).

## Options

| Option | Values | Default | Behavior |
|---|---|---|---|
| `--format FORMAT` | `summary`, `json`, `csv`, `html` | `summary` | Output format |
| `--output FILE` | path or `-` | summary: stdout; exports: `tmp/package_metrics/report.<format>`; HTML: `report.output`, else `tmp/package_metrics/report.html` | Destination; `-` writes to stdout; missing parent directories are created |
| `--report-title TITLE` | non-empty string | `report.title`, else `PackageMetrics — Architecture report: <paths>` | Title of the HTML report; ignored by other formats |
| `--grouping LEVEL` | `namespace`, `file`, `class` | `namespace` | Package granularity |
| `--exclude GLOB` | glob | — | Repeatable; adds exclusions to those from the file |
| `--config FILE` | path | `.package_metrics.yml` if present | Configuration file |
| `--fail-above-distance N` | number in `[0, 1]` | — | Sets the distance threshold and **enables** exit code 1 |
| `--threshold-distance N` | number in `[0, 1]` | — | Informational distance threshold (status), no gate |
| `--threshold-afferent N` | integer `>= 0` | — | Informational `Ca` threshold |
| `--threshold-efferent N` | integer `>= 0` | — | Informational `Ce` threshold |
| `--thresholds` | flag | off | Prints effective thresholds and per-package status |
| `--version` | flag | — | Prints the gem version |
| `--help` | flag | — | Prints help |

The help text lists `html` and `--report-title`.

## HTML destination resolution

```text
--output FILE            (highest precedence; - means stdout)
report.output            (configuration file)
tmp/package_metrics/report.html   (default)
```

`report.output` and `report.title` apply only to `--format html`.

## Streams

- **stdout**: summary, JSON/CSV/HTML with `--output -`, `--thresholds` output,
  `--version`, `--help`. All stdout text is UTF-8 and ends with a newline; one is
  appended when the content does not already end with one.
- **stderr**: skipped-file warnings, empty-scope warnings, unknown configuration
  keys, and error messages.

When the primary output goes to a file, it is never mixed with the `--thresholds`
table: the report/export stays in the file, and the threshold table prints to
stdout. When `--output -` is combined with `--thresholds`, both are written to
stdout — the primary output first, then the threshold table.

## Precedence

`CLI > configuration file > defaults`.

- Positional `PATHS` replace the file's `paths`.
- `--exclude` is **additive** to the file's excludes.
- `--grouping` and threshold options replace the file's values.
- `--fail-above-distance` prevails over `thresholds.distance` and enables the
  gate.
- `--report-title` prevails over `report.title`; `--output` prevails over
  `report.output`.

## Empty scope

When no Ruby file is found:

- `stderr` receives `no Ruby files found in scope`;
- **HTML**: a valid report is still written (or sent to stdout), stating that no
  packages were analyzed; exit code 0;
- summary, JSON, and CSV keep their current behavior (warning only, no output);
  exit code 0.

## Exit codes

| Code | When |
|---|---|
| `0` | Success, including an empty scope (with a warning) |
| `1` | `--fail-above-distance N` active and at least one package with `D > N` |
| `2` | Usage error, invalid configuration, nonexistent path, empty title, unsupported format, or a destination that cannot be written (any format) |

`Ca`, `Ce`, and `thresholds.distance` thresholds without `--fail-above-distance`
**never** change the exit code.

## Examples

```sh
# terminal summary (default)
package-metrics analyze lib/

# self-contained HTML report to the default path
package-metrics analyze lib/ --format html

# HTML to a chosen file with an explicit title
package-metrics analyze lib/ --format html \
  --report-title "Billing architecture" --output tmp/billing.html

# HTML on stdout (same semantics as JSON/CSV)
package-metrics analyze lib/ --format html --output -

# JSON and CSV (unchanged)
package-metrics analyze lib/ --format json --output -
package-metrics analyze lib/ --format csv --output tmp/metrics.csv

# CI gate
package-metrics analyze lib/ --fail-above-distance 0.7
```

## Common errors

| Situation | Message (stderr) | Code |
|---|---|---|
| nonexistent path | `path not found: <path>` | 2 |
| unsupported format | `unsupported format: <value>; use summary, json, csv, or html` | 2 |
| invalid configuration | `invalid configuration: <reason>` | 2 |
| empty report title | `report title cannot be empty` | 2 |
| unwritable destination | `cannot write <path>: <reason>` | 2 |
| no `*.rb` in scope | `no Ruby files found in scope` (warning) | 0 |
