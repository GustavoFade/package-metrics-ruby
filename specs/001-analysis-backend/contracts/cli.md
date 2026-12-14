# Contract — CLI

**Feature**: `001-analysis-backend` | **Version**: 1.0

## Usage

```sh
package-metrics analyze [PATHS...] [options]
package-metrics analyze --config .package_metrics.yml
package-metrics --version
package-metrics --help
```

`PATHS` are relative to the working directory. If omitted, the configuration
file's `paths` are used; if neither exists, it is a usage error (code 2).

## Options

| Option | Values | Default | Behavior |
|---|---|---|---|
| `--format FORMAT` | `json`, `csv` | terminal summary | export format; `html` is rejected in this feature |
| `--output FILE` | path or `-` | `tmp/package_metrics/report.<format>` | export destination; `-` = `stdout`; missing parent directories are created |
| `--grouping LEVEL` | `namespace`, `file`, `class` | `namespace` | package granularity |
| `--exclude GLOB` | glob | — | repeatable; adds exclusions to those from the file |
| `--config FILE` | path | `.package_metrics.yml` if present | configuration file |
| `--fail-above-distance N` | number in `[0,1]` | — | sets the distance threshold and **enables** exit code 1 |
| `--threshold-distance N` | number in `[0,1]` | — | informational distance threshold (status), no gate |
| `--threshold-afferent N` | integer `>= 0` | — | informational `Ca` threshold |
| `--threshold-efferent N` | integer `>= 0` | — | informational `Ce` threshold |
| `--thresholds` | flag | off | prints effective thresholds and per-package status |
| `--version` | flag | — | prints the gem version |
| `--help` | flag | — | prints help |

## Streams

- **stdout**: summary, JSON/CSV with `--output -`, `--thresholds` output,
  `--version`, `--help`.
- **stderr**: skipped-file warnings, empty-scope warnings, unknown configuration
  keys, and error messages.

## Precedence

`CLI > configuration file > defaults`.

- Positional `PATHS` replace the file's `paths`.
- `--exclude` is **additive** to the file's excludes.
- `--grouping` and threshold options replace the file's values.
- `--fail-above-distance` prevails over `thresholds.distance` and enables the
  gate.

## Exit codes

| Code | When |
|---|---|
| `0` | success, including when no file was analyzed (with a warning) |
| `1` | `--fail-above-distance N` active and at least one package with `D > N` |
| `2` | usage error, invalid configuration, nonexistent path, or unsupported format |

`Ca`, `Ce`, and `thresholds.distance` thresholds without `--fail-above-distance`
**never** change the exit code.

## Examples

```sh
# terminal summary
package-metrics analyze lib/

# JSON on stdout (ideal for CI and pipes)
package-metrics analyze lib/ --format json --output -

# CSV to a file
package-metrics analyze lib/ --format csv --output tmp/metrics.csv

# CI gate
package-metrics analyze lib/ --fail-above-distance 0.7

# status of all three thresholds
package-metrics analyze lib/ --thresholds \
  --threshold-distance 0.7 --threshold-afferent 20 --threshold-efferent 20
```

## Common errors

| Situation | Message (stderr) | Code |
|---|---|---|
| nonexistent path | `path not found: <path>` | 2 |
| `html` format | `html format is not part of this delivery; use json or csv` | 2 |
| invalid YAML | `invalid configuration: <reason>` | 2 |
| no `*.rb` in scope | `no Ruby files found in scope` (warning) | 0 |
