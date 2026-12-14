# Data Model — Interactive HTML Architecture Report

**Feature**: `003-html-report` | **Date**: 2026-12-14

The report introduces **no new analysis domain data**. It is a presentation over
the immutable `AnalysisResult` delivered by `001-analysis-backend` and adds only
short-lived, deterministic view objects built at render time.

## Reused analysis entities (source of truth)

| Entity | Layer | Role in the report |
|---|---|---|
| `Report::AnalysisResult` | `report/` | Root input: schema/tool versions, metadata, overview, packages, ranking, skipped files, threshold statuses |
| `Report::Metadata` | `report/` | Paths, grouping, sorted excludes, thresholds, distance gate |
| `Report::Overview` | `report/` | Package count, average distance, packages above distance, skipped count, zone counts |
| `Report::Ranking` | `report/` | Deterministic issue order: distance desc, total coupling desc, name asc |
| `Report::ThresholdStatus` | `report/` | Per package/metric: limit, value, `ok` / `exceeded` / `not_configured` |
| `Report::SkippedFile` | `report/` | Path, reason, message |
| `Graph::Package` | `graph/` | Name, type counts, `Ca`, `Ce`, `A`, `I`, `D`, zone, sorted dependencies and dependents |

No field is recomputed. `A`, `I`, and `D` come from `Package`; statuses come from
`AnalysisResult.threshold_statuses`; ordering comes from `AnalysisResult`.

## New report entities

### `Report::Payload`

A pure function object: `Payload.call(result)` returns the exact hash documented
by the data contract of feature 001
(`specs/001-analysis-backend/contracts/report-data.md`, schema `1.0`):
`schema_version`, `tool_version`,
`analysis`, `overview`, `packages`, `ranking`, `skipped_files`,
`threshold_statuses`.

- **Consumers**: `JsonExporter` (pretty JSON) and `HtmlExporter` (compact,
  script-safe JSON embedded in the page).
- **Invariants**: immutable result in, plain Hash out; ordering per the contract;
  no timestamps; no environment-derived absolute paths (provided paths are kept
  as given).

### `Report::Html::View`

Presentation model passed to the ERB template. Fields:

| Field | Type | Rule |
|---|---|---|
| `title` | String | Effective title; never empty (default derived from paths) |
| `metadata_rows` | Array of `[label, value]` | Paths, grouping, excludes, thresholds, gate, tool version, schema version |
| `overview` | Hash | Values from `Overview`, formatted for display |
| `zone_legend` | Array of `ZoneLegend` | `pain`, `uselessness`, `adequate` with label, symbol, count |
| `status_legend` | Array of `StatusLegend` | `ok`, `exceeded`, `not_configured` with label and symbol |
| `packages` | Array of `PackageView` | One per package, in `AnalysisResult` order |
| `ranking` | Array of `PackageView` | First 10 entries of the ranking resolved to views |
| `scatter_plot` | `ScatterPlot` | Deterministic inline SVG |
| `skipped_files` | Array of `SkippedFile` | Sorted by path, as in the result |
| `thresholds` | Hash | Effective thresholds, including `nil` for unconfigured |
| `embedded_json` | String | Script-safe compact JSON from `Payload` |

### `Report::Html::PackageView`

One package in the table, details, and diagram. Fields:

| Field | Type | Rule |
|---|---|---|
| `id` | String | `pkg-%04d`, sequential over the sorted package list |
| `name` | String | Raw name; escaped only at render time |
| `type_count` / `abstract_type_count` | Integer | Raw counts |
| `afferent_coupling` / `efferent_coupling` | Integer | Raw counts |
| `abstractness` / `instability` / `distance` | Float | Raw values; display formatting applied by the view methods |
| `zone` | Symbol | `pain`, `uselessness`, or `adequate` |
| `zone_label` / `zone_symbol` | String | Human label and distinct symbol |
| `statuses` | Hash | Metric → `ThresholdStatus` (`distance`, `afferent`, `efferent`) |
| `distance_exceeded` | Boolean | `statuses[:distance].status == :exceeded` |
| `dependencies` / `dependents` | Array of `PackageLink` | Target name + `id` fragment of the related package |
| `point` | `ChartPoint` | SVG coordinates and shape |

Formatting methods: `abstractness_text`, `instability_text`, `distance_text`
(two decimals in table cells), `abstractness_full`, `instability_full`,
`distance_full` (four decimals in details/tooltips). Numeric `data-*` attributes
use the same two-decimal values as the visible cells (locale-independent), so
sorting always agrees with the displayed numbers; integers are written unformatted.

### `Report::Html::ChartPoint`

| Field | Rule |
|---|---|
| `x` | `plot_left + instability × plot_width`, rounded to 2 decimals |
| `y` | `plot_top + (1 − abstractness) × plot_height`, rounded to 2 decimals |
| `shape` | `circle` (adequate), `triangle` (pain), `square` (uselessness) |
| `title` | Package name plus `A`, `I`, `D`, `Ca`, `Ce`, zone — escaped at render |

### `Report::Html::ZoneLegend` / `StatusLegend`

Static presentation records: `key`, `label` (English), `symbol`, and optional
`count` for zones. Symbols are fixed constants shared by table, diagram, and
legend; text labels are always present, so color is never the only channel.

### Browser-only state (not serialized)

| State | Storage | Default | Rules |
|---|---|---|---|
| Selected package | In-memory + URL fragment (`#pkg-NNNN`) | none | Details section shows guidance until a package is selected; related links update selection; unknown fragments leave the guidance state |
| Sort column/direction | In-memory | name ascending | The first click on a new column sorts ascending; clicking the active column toggles ascending/descending; `aria-sort` reflects the active column |
| Zone filter | In-memory | all zones | Combined with the name filter |
| Name filter | In-memory | empty | Case-insensitive substring match |
| Theme | `localStorage["package_metrics.theme"]` | `light` | Only `light`/`dark` accepted; per browser origin/device; read/write wrapped in `try/catch`; when storage is unavailable, blocked, or full, the toggle works for the session without persistence |

None of this state affects the generated file; two renderings of the same
`AnalysisResult` and title are byte-identical.

## Invariants

1. **Single source**: every displayed value maps to a field of `AnalysisResult`;
   no metric is recalculated (FR-017).
2. **Determinism**: package order, ids, ranking order, skipped-file order,
   embedded JSON key order, decimal formatting, and SVG coordinates are stable;
   no timestamp, random value, locale-dependent output, or environment-derived
   absolute path. Analyzed paths are recorded exactly as provided (FR-013).
3. **Escaping**: every dynamic string passes through `Html::Escaping.escape`;
   embedded JSON uses script-safe JSON escapes that preserve the decoded values,
   so the parsed payload is identical to the JSON export (FR-012/FR-017).
4. **Status semantics**: `exceeded` only when a limit exists and `value > limit`;
   `not_configured` when the limit is `nil`; no package is flagged against an
   absent threshold (FR-018). When the distance threshold is `nil`,
   `Overview.packages_above_distance` is `0`.
5. **Redundant encoding**: zone and status are always text + symbol + color
   (FR-018/SC-006).
6. **Section completeness**: for any non-empty analysis the overview, metadata,
   ranking, diagram, table, details section, and skipped-files section are
   present (SC-010).
7. **Empty analysis**: valid document, zeroed overview, explicit empty-state
   text, no failure (FR-019).
8. **Self-containment**: no `http://`/`https://` resource references, no
   `src=`/`@import`/remote fonts (FR-002/SC-004).

## Embedded data contract

The `<script type="application/json" id="package-metrics-data">` block contains
the compact form of `Payload.call(result)`:

- identical keys and values to the JSON export (schema `1.0`);
- packages ordered by name, ranking in issue order, skipped files by path,
  statuses by package then metric;
- `<`, `>`, `&`, U+2028, and U+2029 written as the JSON escapes `\u003c`,
  `\u003e`, `\u0026`, `\u2028`, and `\u2029`, so the block cannot terminate
  early and the decoded payload remains identical to the JSON export;
- no timestamp, host, or environment-derived absolute path (provided paths are
  kept as given).

The client script reads this block to render the details section and to build
related-package links; it never writes user data with `innerHTML`.

## Validation rules

| Rule | Where enforced |
|---|---|
| Title non-empty; `report` must be a mapping; `title`/`output` are strings | `Configuration` (exit 2 on invalid) |
| `--report-title` overrides `report.title`; `--output` overrides `report.output` | `CLI` |
| Output `-` writes the HTML to stdout | `CLI` |
| Empty scope still writes the HTML report | `CLI` (`html` only) |
| Unknown keys inside `report` | Warn in file mode; the `report` section itself is rejected in strict hash mode |
| Templates present in the packaged gem | Gemspec + spec |
