# PackageMetrics

[![Ruby](https://img.shields.io/badge/ruby-%3E%3D%203.1-red.svg)](https://www.ruby-lang.org)

A Ruby gem for **static analysis of software architecture metrics**. From the
source code, PackageMetrics calculates the coupling and abstraction metrics
proposed by Robert C. Martin and generates an **interactive HTML report** so
architects can identify problematic packages, improper dependencies, and
violations of the main sequence.

- **Afferent coupling** (`Ca`)
- **Efferent coupling** (`Ce`)
- **Abstractness** (`A`)
- **Instability** (`I`)
- **Distance from the main sequence** (`D`)

## How it works

The analyzer walks the Ruby files of the project, builds a **dependency graph
between packages** (namespaces by default) from the constant references and
resolved `require`/`require_relative`/`require_all` loads in the code, and
calculates the metrics over that graph. The result is consolidated
into a report with a per-package view, a coupling ranking, and an `A × I`
scatter plot positioning each package relative to the main sequence.

```
lib/  ──►  Parser (AST)  ──►  Dependency graph  ──►  Calculators  ──►  Report
           (Prism)           (packages + edges)      (Ca, Ce, A, I, D)   (HTML / JSON)
```

## Metrics

| Metric | Name | Definition |
| --- | --- | --- |
| `Ca` | Afferent coupling | Number of packages **outside** the analyzed package that depend on it. |
| `Ce` | Efferent coupling | Number of packages **outside** the analyzed package that it depends on. |
| `A`  | Abstractness | `abstract_type_count / type_count` in the package (0.0 – 1.0). |
| `I`  | Instability | `efferent_coupling / (afferent_coupling + efferent_coupling)`, or `0.0` when both are zero. Ranges from 0 (stable, everything depends on it) to 1 (unstable, it depends on everything). |
| `D`  | Distance from the main sequence | `|abstractness + instability − 1|`. Distance from the package to the ideal line `abstractness + instability = 1`. |

### Main sequence

The **main sequence** is the line `abstractness + instability = 1`, where stable
packages are abstract and unstable packages are concrete. Packages far from this
line are candidates for review:

```
A (Abstractness)
1.0 ┤
    │  Zone of      ╲
    │  Uselessness    ╲   ← main sequence (A + I = 1)
    │                   ╲
    │                     ╲
    │                       ╲
    │  Zone of Pain           ╲
0.0 └──────────────────────────────── I (Instability)
    0.0                             1.0
```

- **Zone of Pain** (`distance >= 0.7`, `abstractness < 0.5`,
  `instability < 0.5`): highly stable and concrete packages — any change to them
  impacts many dependents.
- **Zone of Uselessness** (`distance >= 0.7`, `abstractness >= 0.5`,
  `instability >= 0.5`): abstract and unstable packages that nobody uses.

## Installation

Add it to your `Gemfile`:

```ruby
gem "package-metrics"
```

Then run:

```sh
bundle install
```

Or install it directly:

```sh
gem install package-metrics
```

**Requirements:** Ruby >= 3.1. The analysis uses [Prism](https://github.com/ruby/prism)
to parse the source code.

## Usage

### Command line

```sh
# Analyze lib/ and print the terminal summary (default output)
package-metrics analyze lib/

# Export JSON to stdout (ideal for CI and pipes)
package-metrics analyze lib/ --format json --output -

# Export CSV to a file
package-metrics analyze lib/ --format csv --output tmp/metrics.csv

# Generate the self-contained HTML report (default: tmp/package_metrics/report.html)
package-metrics analyze lib/ --format html
package-metrics analyze lib/ --format html --output tmp/architecture.html

# CI gate: exit code 1 when any package has D > 0.7
package-metrics analyze lib/ --fail-above-distance 0.7

# Report the configured distance, Ca, and Ce thresholds per package
package-metrics analyze lib/ --thresholds \
  --threshold-distance 0.7 --threshold-afferent 20 --threshold-efferent 20
```

Main options:

| Option | Description |
| --- | --- |
| `--format summary\|json\|csv\|html` | Output format (default: `summary`). |
| `--output FILE` | Destination file; `-` writes to stdout. Default for exports: `tmp/package_metrics/report.<format>`. |
| `--report-title TITLE` | Title of the HTML report (ignored by other formats). |
| `--grouping namespace\|file\|class` | Metric aggregation level (default: `namespace`). |
| `--exclude GLOB` | Adds an exclusion pattern (repeatable; additive to the file). |
| `--config FILE` | Configuration file path (default: `.package_metrics.yml` when present). |
| `--fail-above-distance N` | Sets the distance threshold and returns exit code `1` if any package has `D > N`. |
| `--threshold-distance N` | Informational distance threshold (no gate). |
| `--threshold-afferent N` | Informational `Ca` threshold (no gate). |
| `--threshold-efferent N` | Informational `Ce` threshold (no gate). |
| `--thresholds` | Prints the effective thresholds and each package's status. |
| `--version` / `--help` | Prints the version or usage. |

Exit codes:

| Code | When |
| --- | --- |
| `0` | Success, including an empty scope (with a warning). |
| `1` | `--fail-above-distance` active and at least one package exceeds it. |
| `2` | Usage error, invalid configuration, nonexistent path, unsupported format, or a destination that cannot be written. |

`Ca`, `Ce`, and `--threshold-distance` without `--fail-above-distance` never
change the exit code. Skipped-file and empty-scope warnings go to `stderr`.

### Ruby API

```ruby
require "package_metrics"

result = PackageMetrics.analyze("lib")

result.packages.each do |package|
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

result.package("MyApp::Billing")  # => Package or nil
result.overview.package_count
result.ranking                    # package names ordered by D, coupling, name
result.skipped_files              # files not analyzed, with stable reasons
result.metadata.grouping          # effective paths, grouping, excludes, thresholds
```

Programmatic configuration (`Hash` or `PackageMetrics::Configuration`):

```ruby
PackageMetrics.analyze(
  ["lib", "app"],
  config: { grouping: :file, thresholds: { distance: 0.7 } }
)
```

Exporters are pure functions; the CLI decides where to write:

```ruby
PackageMetrics::Report::Summary.call(result)       # terminal text
PackageMetrics::Report::JsonExporter.call(result)  # JSON schema 1.0
PackageMetrics::Report::CsvExporter.call(result)   # CSV (RFC 4180)
PackageMetrics::Report::HtmlExporter.call(result)  # self-contained HTML
PackageMetrics::Report::HtmlExporter.call(result, title: "Architecture")
```

Each `PackageMetrics::Graph::Package` exposes:

```ruby
package.name                 # => "MyApp::Billing"
package.afferent_coupling    # => 3  (Ca)
package.efferent_coupling    # => 2  (Ce)
package.abstractness         # => 0.5 (A)
package.instability          # => 0.4 (I)
package.distance             # => 0.1 (D)
package.zone                 # => :adequate, :pain, or :uselessness
package.dependencies         # packages it depends on (sorted)
package.dependents           # packages that depend on it (sorted)
```

The result is immutable and deterministic: no timestamps, no absolute paths,
and no network access.

## HTML report

The HTML report is a single self-contained file generated from the same
analysis result behind the terminal summary and the JSON/CSV exports:

```sh
# default destination: tmp/package_metrics/report.html
package-metrics analyze lib/ --format html

# explicit destination
package-metrics analyze lib/ --format html --output tmp/architecture.html

# stdout, with the same semantics as JSON and CSV
package-metrics analyze lib/ --format html --output -
```

The file embeds its styles and scripts and issues **no network requests**: it
opens identically from the filesystem (`file://`) and from any static server. It
contains the overview, the analysis metadata, the issue ranking, the complete
metrics table, the package details region, and the skipped files. Every value is
escaped, so package names and messages from the analyzed project are always
displayed literally.

The empty scope keeps the `no Ruby files found in scope` warning on `stderr` and
still writes a valid report stating that no packages were analyzed.

Inside the page:

- **Diagram** — every package is plotted on the `A × I` main sequence; marker
  shapes and the legend distinguish the zones of pain, uselessness, and adequate
  design.
- **Sorting and filtering** — clicking a column header sorts the table (a new
  column starts ascending; clicking the active column toggles the direction).
  The name and zone filters narrow the rows and show how many are visible.
- **Package details** — selecting a package from the table, diagram, ranking, or
  a related link fills the details section with its metrics, threshold statuses,
  dependencies, and dependents, and updates the `#pkg-NNNN` fragment.
- **Theme** — the header button switches between light and dark; the choice is
  remembered in the browser (`localStorage`) and the page opens in light when no
  choice is stored.
- **No scripts** — the overview, metadata, ranking, diagram, complete metrics
  table, and skipped files are rendered in the markup, so they remain readable
  when JavaScript is unavailable; the details section then shows its guidance.

### Report configuration

The title and destination can also come from the configuration file:

```yaml
report:
  title: "Architecture — My Project"
  output: tmp/package_metrics/report.html
```

Precedence:

| Setting | CLI | File | Default |
| --- | --- | --- | --- |
| Title | `--report-title` | `report.title` | `PackageMetrics — Architecture report: <paths>` |
| Destination | `--output` | `report.output` | `tmp/package_metrics/report.html` |

`--report-title` and the `report` section apply only to `--format html`. An empty
title is an error (exit code `2`). Unknown keys inside `report` produce a warning
and are ignored in the configuration file; a programmatic `config:` hash rejects
`report` like any other unknown key.

The generated scripts are ES5-compatible and the page targets the last two major
versions of Chrome, Firefox, Safari, and Edge. If a destination cannot be written
(permission error, invalid directory), the command prints
`cannot write <path>: <reason>` on `stderr` and exits with code `2` without a
stack trace, for every format.

## Configuration

Create a `.package_metrics.yml` file at the project root (or pass `--config FILE`):

```yaml
paths:
  - lib

exclude:
  - "**/spec/**"
  - "**/vendor/**"
  - "**/generated/**"

grouping: namespace   # namespace | file | class

thresholds:
  distance: 0.7       # warn when D > 0.7
  afferent: 20        # warn when Ca > 20
  efferent: 20        # warn when Ce > 20

report:               # used by --format html only
  title: "Architecture — My Project"
  output: tmp/package_metrics/report.html
```

```sh
package-metrics analyze --config .package_metrics.yml
```

The file is read with `YAML.safe_load` (no permitted classes, no aliases).
Unknown keys produce a warning on `stderr` and are ignored; unknown keys inside
`report` warn with `unknown report configuration key`. Invalid YAML, an unknown
grouping, a distance outside `[0, 1]`, a negative `Ca`/`Ce` threshold, a
non-mapping `report`, or an empty `report.title`/`report.output` exit with code
`2`.

**Precedence: CLI > configuration file > defaults.**

- Positional `PATHS` replace the file's `paths`.
- `--exclude` is additive to the file's `exclude` list.
- `--grouping` and threshold options replace the file's values.
- `--fail-above-distance` prevails over `thresholds.distance` and enables the
  gate.
- `--report-title` prevails over `report.title`; `--output` prevails over
  `report.output`.

Paths and exclusions are resolved from the working directory (not the config
file's directory). Exclusions use `File.fnmatch` with
`FNM_PATHNAME | FNM_EXTGLOB` over POSIX relative paths.

## Limitations

- The analysis is **static**: the analyzed code is never loaded or executed.
  Dynamic calls (`send`, `const_get`, `method_missing`, conditional autoload)
  are not detected.
- References to constants from external gems are ignored; only dependencies
  internal to the analyzed scope enter the graph.
- `require` is resolved against the analysis roots and, when unique, a path
  suffix. Ambiguous or external targets are ignored.
- `require_all` is a coarse dependency: every in-scope Ruby file under the
  resolved directory becomes a dependency.
- Load directives with dynamic arguments (`require expr`, interpolated paths)
  are ignored.
- Inheritance and ancestors are not resolved; a superclass constant is counted
  only when it resolves to an internal type, like any other reference.
- Anonymous classes and `Struct.new`/`Class.new` are associated with the
  namespace where they are defined.
- A module that only contains other declarations acts as a namespace and is not
  counted as a type; modules with their own methods count as abstract types.
- The HTML report is a single snapshot of one analysis run; historical trends
  and multi-page reports are out of scope.
- The report theme choice is stored per browser origin/device. When
  `localStorage` is unavailable, blocked, or full, the toggle keeps working for
  the session without persistence.

## Performance

The analysis reads and parses each file at most once, keeps compact records
instead of ASTs, memoizes namespace resolution per analysis, stores edges in a
`Set`, and builds/traverses the graph in `O(V + E)`. Metrics and exports are
derived from the same in-memory result.

The benchmark is an on-demand script and is **not** part of the default suite:

```sh
bundle exec ruby spec/benchmarks/analysis_benchmark.rb
```

It generates a synthetic 1,000-file project in a temporary directory and reports
parser, graph/metrics, export, HTML render, and end-to-end timings. Target
(SC-006): 1,000 Ruby files in under 60 seconds.

Baseline results for this delivery (Ruby 4.0.1, Linux x86_64/WSL2, single run of
`benchmark-ips` with 1-second warmup and 3-second measurement per stage):

| Stage (1,000 files) | Iterations/s | Time per iteration |
| --- | ---: | ---: |
| Parser (discovery + read + Prism parse + extraction) | 10.3 | 97.04 ms |
| Graph (1,000 packages, 1,000 edges, derived couplings) | 256.1 | 3.90 ms |
| Metrics (1,000 `Package` objects derived) | 505.4 | 1.98 ms |
| Export (summary + JSON + CSV) | 65.6 | 15.23 ms |
| HTML export (1,000 packages) | 26.7 | 37.42 ms |
| **End to end** (`PackageMetrics.analyze`) | **7.9** | **126.29 ms** |

The end-to-end analysis of 1,000 files is two orders of magnitude below the
60-second target (SC-006). Parsing dominates the runtime; the graph, metrics,
and export stages are proportional to the input.

The HTML report for 1,000 packages renders in about 37 ms and is about 2.63 MB
(2,631,403 bytes) of self-contained markup, styles, scripts, and embedded data.
The browser-side target (interactive in under 2 seconds, SC-007) is validated
manually with the quickstart, since the suite has no browser dependency.

## Development

### Environment setup

The canonical environment is Docker Compose with the same `ruby:3.3-slim` image
used in CI:

```sh
git clone https://github.com/<org>/package-metrics.git
cd package-metrics
docker compose build
docker compose run --rm app bundle install
```

Local execution with Ruby >= 3.1 is also supported:

```sh
bundle install
```

### Tests

Tests are written with **RSpec** and cover the parser, graph, metrics, reports,
configuration, API, and the full CLI flow:

```sh
bundle exec rspec
```

CI enforces **100% line coverage** over `lib/` through SimpleCov. Run the same
gate locally with:

```sh
COVERAGE=true bundle exec rspec
```

The run exits non-zero when any line in `lib/` is unexecuted. `version.rb` is
excluded because Bundler loads it from the gemspec before SimpleCov starts.

The suite uses complementary resources:

- **Fixtures** (`spec/fixtures/projects/`) — small real Ruby projects, each
  isolating one scenario (`clean_layers`, `cyclic_dependencies`, `god_package`,
  `abstractness`, `multi_file_namespace`, `external_constants`,
  `load_directives`, `invalid_files`, `empty_scope`).
- **Golden files** (`spec/fixtures/expected/`) — hand-calculated JSON and CSV
  outputs for `clean_layers`, compared byte for byte.
- **FactoryBot factories** (`spec/factories/`) — builders for `type_definition`,
  `reference`, `package`, `dependency_graph`, and `analysis_result`.

### Project structure

```
package-metrics/
├── bin/
│   └── package-metrics          # CLI executable
├── lib/
│   ├── package_metrics.rb       # public API: PackageMetrics.analyze
│   └── package_metrics/
│       ├── cli.rb               # argument parsing, options, exit codes
│       ├── configuration.rb     # .package_metrics.yml and precedence
│       ├── analysis.rb          # orchestration parser → graph → metrics → report
│       ├── parser/              # file reading and Prism extraction
│       ├── graph/               # registry, resolution, grouping, graph, Package
│       ├── metrics/             # calculators: Ca, Ce, A, I, D, zone
│       └── report/              # AnalysisResult, summary, JSON, CSV
├── examples/simple_app/         # example project used end to end
├── spec/
│   ├── factories/               # FactoryBot factories
│   ├── fixtures/                # scenario projects and golden files
│   ├── integration/             # fixture, CLI, and configuration integration
│   ├── benchmarks/              # on-demand performance benchmark
│   └── package_metrics/         # specs by component
├── Dockerfile
└── docker-compose.yml
```

### Useful commands

```sh
# Quality gates (Docker Compose — same image and commands as CI)
docker compose run --rm app bundle exec rspec
COVERAGE=true docker compose run --rm app bundle exec rspec
docker compose run --rm app bundle exec rubocop
docker compose run --rm app bin/package-metrics analyze examples/simple_app/lib \
  --format json --output -

# Local equivalents
bundle exec rake spec
COVERAGE=true bundle exec rspec
bundle exec rubocop
bin/package-metrics analyze examples/simple_app/lib

# Performance benchmark (on demand)
bundle exec ruby spec/benchmarks/analysis_benchmark.rb

# Packaging
gem build package-metrics.gemspec
```

## Contributing

1. Fork the project.
2. Create a branch for your change (`git checkout -b feature/new-metric`).
3. Add tests (fixtures and factories where applicable) and make sure
   `bundle exec rspec` passes with no RuboCop offenses.
4. Analyze `examples/simple_app/lib` and confirm the report still renders.
5. Open a pull request describing the added behavior and which principle of the
   project constitution it affects.

## License

Distributed under the [MIT](LICENSE) license.
