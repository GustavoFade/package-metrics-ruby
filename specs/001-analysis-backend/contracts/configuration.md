# Contract — Configuration (`.package_metrics.yml`)

**Feature**: `001-analysis-backend` | **Version**: 1.0

## Schema

```yaml
paths:
  - lib
  - app

exclude:
  - "**/spec/**"
  - "**/vendor/**"
  - "**/generated/**"

grouping: namespace            # namespace | file | class

thresholds:
  distance: 0.7                # warn when D > 0.7 (0.0..1.0)
  afferent: 20                 # warn when Ca > 20 (integer >= 0)
  efferent: 20                 # warn when Ce > 20 (integer >= 0)
```

| Field | Type | Required | Default | Rule |
|---|---|---|---|---|
| `paths` | list of strings | yes, if there is no `PATHS` on the CLI | — | paths relative to the working directory |
| `exclude` | list of globs | no | `[]` | applied to relative paths |
| `grouping` | string | no | `namespace` | `namespace`, `file`, or `class` |
| `thresholds` | map | no | all `nil` | see below |
| `thresholds.distance` | number | no | `nil` | `0.0..1.0`; warns when `D > threshold` |
| `thresholds.afferent` | integer | no | `nil` | `>= 0`; warns when `Ca > threshold` |
| `thresholds.efferent` | integer | no | `nil` | `>= 0`; warns when `Ce > threshold` |

### Reserved `report` key

The README documents a `report` section (HTML title and destination). It is
**accepted and ignored** in this feature because HTML is out of scope; it
remains reserved for the future frontend. Other unknown keys produce a warning
on `stderr` and are ignored.

## Loading

1. Explicit `--config FILE`: the file MUST exist. Absence or invalid YAML ⇒
   error 2.
2. Without `--config`: load `.package_metrics.yml` from the working directory, if
   it exists.
3. Without a file: defaults only.

Read with `YAML.safe_load` (no permitted classes, no aliases). The file may be
empty; in that case the defaults apply.

## Precedence

```text
CLI > configuration file > defaults
```

| Item | CLI | Replacement |
|---|---|---|
| `paths` | `PATHS...` | positional paths replace the file list |
| `exclude` | `--exclude GLOB` | additive (union) |
| `grouping` | `--grouping` | replaces |
| `thresholds.distance` | `--threshold-distance` / `--fail-above-distance` | replaces |
| `thresholds.afferent` | `--threshold-afferent` | replaces |
| `thresholds.efferent` | `--threshold-efferent` | replaces |

In addition to replacing `distance`, `--fail-above-distance` enables exit code 1
when any package exceeds the threshold.

## Paths and exclusions

- Relative paths are resolved from the working directory (not from the
  configuration file).
- Exclusions use
  `File.fnmatch(pattern, relative_path, File::FNM_PATHNAME | File::FNM_EXTGLOB)`
  with POSIX paths (`/`).
- `**/spec/**` excludes any file under a `spec` directory at any level.
- The analysis only considers files ending in `.rb`.

## Validation

| Situation | Result |
|---|---|
| `paths` missing on CLI and in the file | `ConfigurationError` / code 2 |
| empty `paths` | `ConfigurationError` / code 2 |
| `grouping` outside the enum | `ConfigurationError` / code 2 |
| `distance` outside `[0,1]` | `ConfigurationError` / code 2 |
| negative or non-integer `afferent`/`efferent` | `ConfigurationError` / code 2 |
| invalid YAML | `ConfigurationError` / code 2 |
| unknown key | warning on `stderr`; continue |
| `report` present | ignored; continue |

## Full example

```yaml
paths:
  - lib

exclude:
  - "**/spec/**"
  - "**/vendor/**"

grouping: namespace

thresholds:
  distance: 0.7
  afferent: 20
  efferent: 20

report:                     # reserved for the frontend; ignored by this backend
  title: "Architecture — My Project"
  output: tmp/package_metrics/report.html
```
