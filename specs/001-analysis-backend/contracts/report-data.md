# Contract — Report Data (JSON, CSV, and summary)

**Feature**: `001-analysis-backend` | **Schema version**: `1.0`

This is the data contract (FR-010) consumed by the exports and the future
frontend. It derives exclusively from `AnalysisResult` and contains **no**
timestamp, environment-derived absolute path, or unstable ordering.

## JSON

```json
{
  "schema_version": "1.0",
  "tool_version": "0.1.0",
  "analysis": {
    "paths": ["lib"],
    "grouping": "namespace",
    "excludes": ["**/spec/**"],
    "thresholds": { "distance": 0.7, "afferent": 20, "efferent": 20 },
    "fail_above_distance": null
  },
  "overview": {
    "package_count": 4,
    "average_distance": 0.25,
    "packages_above_distance": 0,
    "skipped_file_count": 0,
    "zone_counts": { "pain": 0, "uselessness": 0, "adequate": 4 }
  },
  "packages": [
    {
      "name": "SimpleApp::Billing",
      "type_count": 2,
      "abstract_type_count": 0,
      "afferent_coupling": 1,
      "efferent_coupling": 1,
      "abstractness": 0.0,
      "instability": 0.5,
      "distance": 0.5,
      "zone": "adequate",
      "dependencies": ["SimpleApp::Core"],
      "dependents": ["SimpleApp::Web"]
    }
  ],
  "ranking": ["SimpleApp::Billing", "SimpleApp::Customers", "SimpleApp::Core", "SimpleApp::Web"],
  "skipped_files": [
    { "path": "lib/broken.rb", "reason": "syntax_error", "message": "unexpected token" }
  ],
  "threshold_statuses": [
    {
      "package": "SimpleApp::Billing",
      "metric": "distance",
      "limit": 0.7,
      "value": 0.5,
      "status": "ok"
    }
  ]
}
```

### JSON rules

| Field | Rule |
|---|---|
| `schema_version` | `"1.0"` in this feature; MAJOR on a break, MINOR on a compatible addition |
| `tool_version` | `PackageMetrics::VERSION` |
| `analysis.paths` | provided paths, recorded as provided (not resolved to absolute paths), in the order of the effective configuration |
| `analysis.grouping` | `namespace`, `file`, or `class` |
| `analysis.excludes` | effective patterns, sorted |
| `analysis.thresholds` | effective thresholds; `null` when not configured |
| `analysis.fail_above_distance` | number when the gate is active; `null` otherwise |
| `overview.average_distance` | average `distance`, 4 decimal places; `0.0` with no packages |
| `overview.packages_above_distance` | `0` when there is no distance threshold |
| `packages` | sorted by `name`; numbers with at most 4 decimal places |
| `ranking` | names sorted by `distance` desc, `(afferent_coupling + efferent_coupling)` desc, `name` asc |
| `skipped_files` | sorted by `path`; reasons `read_error`, `encoding_error`, `syntax_error` |
| `threshold_statuses` | sorted by package and metric; status `ok`, `exceeded`, `not_configured` |

Packages with `afferent_coupling + efferent_coupling == 0` have `instability`
`0.0`. `abstractness` is `abstract_type_count / type_count`.

### Zone rule

`pain` when `distance >= 0.7 && abstractness < 0.5 && instability < 0.5`;
`uselessness` when `distance >= 0.7 && abstractness >= 0.5 &&
instability >= 0.5`; otherwise `adequate`.

## CSV

Header plus one row per package, sorted by `name`:

```csv
package,type_count,abstract_type_count,afferent_coupling,efferent_coupling,abstractness,instability,distance,zone,dependencies,dependents,distance_status,afferent_status,efferent_status
SimpleApp::Billing,2,0,1,1,0.0,0.5,0.5,adequate,SimpleApp::Core,SimpleApp::Web,ok,ok,ok
```

| Column | Rule |
|---|---|
| `package` | package name |
| `type_count` / `abstract_type_count` | integers |
| `afferent_coupling` / `efferent_coupling` | integers |
| `abstractness`, `instability`, `distance` | 4 decimal places |
| `zone` | `pain`, `uselessness`, `adequate` |
| `dependencies`, `dependents` | names separated by `;`, sorted; empty = empty field |
| `distance_status`, `afferent_status`, `efferent_status` | `ok`, `exceeded`, `not_configured` |

`dependencies` and `dependents` include edges from constant references and from
resolved `require`/`require_relative`/`require_all` loads.

UTF-8, comma separator, RFC 4180 quoting (stdlib `CSV`). No timestamp column.

## Terminal summary

English text derived from the same `AnalysisResult`:

```text
Analysis: lib/  (grouping: namespace)

Packages: 4   Average distance: 0.2500   Above threshold: 0   Skipped: 0

Package                     Ca  Ce     A     I     D  Zone
SimpleApp::Billing          1   1  0.00  0.50  0.50  adequate
SimpleApp::Core             2   0  0.50  0.00  0.50  adequate
SimpleApp::Customers        1   1  0.00  0.50  0.50  adequate
SimpleApp::Web              0   2  0.00  1.00  0.00  adequate

Top issues:
  1. SimpleApp::Billing    D=0.5000  Ca=1  Ce=1
  2. SimpleApp::Core       D=0.5000  Ca=2  Ce=0
  ...
```

- Zones are displayed in English: `pain`, `uselessness`, `adequate`.
- Warnings for skipped files and empty scope go to `stderr`.
- `--thresholds` appends the table of effective thresholds and per-package
  status.

## Compatibility

- Consumers MUST ignore unknown fields (additive evolution).
- Removing a field or changing its meaning requires a MAJOR bump in
  `schema_version`.
- Golden files in `spec/fixtures/expected/` validate JSON and CSV end to end.
