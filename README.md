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
# Analyze lib/ and print a summary to the terminal
package-metrics analyze lib/

# Generate the HTML report for the architect
package-metrics analyze lib/ --format html --output tmp/architecture.html

# Export data as JSON for integration with other tools
package-metrics analyze lib/ --format json --output tmp/metrics.json
```

Main options:

| Option | Description |
| --- | --- |
| `--format html\|json\|csv` | Output format (default: `html`). |
| `--output FILE` | Destination file (or directory). Default: `tmp/package_metrics/report.html`. |
| `--grouping namespace\|file\|class` | Metric aggregation level (default: `namespace`). |
| `--exclude GLOB` | Excludes paths from the analysis (repeatable). |
| `--config FILE` | Configuration file path. |
| `--fail-above-distance N` | Returns exit code `1` if any package has `D > N` (useful in CI). |
| `--thresholds` | Lists the configured thresholds and each package's status. |

### Ruby API

```ruby
require "package_metrics"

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

# Packages farthest from the main sequence
report.packages.max_by(3, &:distance)

# Generate the HTML programmatically
File.write("architecture.html", report.to_html)
```

Each `PackageMetrics::Package` exposes:

```ruby
package.name                 # => "MyApp::Billing"
package.afferent_coupling    # => 3  (Ca)
package.efferent_coupling    # => 2  (Ce)
package.abstractness         # => 0.5 (A)
package.instability          # => 0.4 (I)
package.distance             # => 0.1 (D)
package.dependencies         # packages it depends on
package.dependents           # packages that depend on it
```

## HTML report

The generated report is self-contained (HTML + CSS + JS embedded, no external
dependencies) and includes:

- **Overview** — total packages analyzed, average `D`, and how many packages
  exceed the configured thresholds;
- **Metrics table** — `Ca`, `Ce`, `A`, `I`, and `D` per package, with sorting
  and filters;
- **`A × I` diagram** — scatter plot with the main sequence, highlighting
  packages in the pain and uselessness zones;
- **Dependency details** — for each package, who depends on it and what it
  depends on;
- **Issue ranking** — packages with the highest distance `D` and the largest
  couplings.

The file can be opened directly in a browser or published to any static server.

## Configuration

Create a `.package_metrics.yml` file at the project root:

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

report:
  title: "Architecture — My Project"
  output: tmp/package_metrics/report.html
```

```sh
package-metrics analyze --config .package_metrics.yml
```

## Limitations

- The analysis is **static**: dynamic calls (`send`, `const_get`,
  `method_missing`, conditional autoload) are not detected.
- References to constants from external gems are ignored; only dependencies
  internal to the project enter the graph.
- Anonymous classes and `Struct.new`/`Class.new` are associated with the
  namespace where they are defined.

## Development

### Environment setup

```sh
git clone https://github.com/<org>/package-metrics.git
cd package-metrics
bundle install
```

### Tests

Tests are written with **RSpec** and cover code analysis and the calculation of
each metric:

```sh
bundle exec rspec
```

The suite uses two complementary resources:

- **Fixtures** (`spec/fixtures/`) — small real Ruby projects used as analyzer
  input. Each fixture isolates one scenario (e.g., `cyclic_dependencies`,
  `clean_layers`, `god_package`) and allows the dependency graph and metrics to
  be verified end to end.
- **FactoryBot factories** (`spec/factories/`) — builders for domain objects
  (`class_metric`, `package`, `dependency_graph`, `analysis_report`), used to
  assemble test scenarios without coupling specs to the parser's internals.

Example usage:

```ruby
# spec/metrics/instability_spec.rb
RSpec.describe PackageMetrics::Metrics::Instability do
  subject(:instability) { described_class.call(package) }

  context "when Ca = 3 and Ce = 2" do
    let(:package) { build(:package, afferent_coupling: 3, efferent_coupling: 2) }

    it { is_expected.to be_within(0.0001).of(0.4) }
  end

  context "when the package has no dependencies" do
    let(:package) { build(:package, afferent_coupling: 0, efferent_coupling: 0) }

    it { is_expected.to eq(0.0) }
  end
end
```

### Project structure

```
package-metrics/
├── bin/
│   └── package-metrics          # CLI executable
├── lib/
│   ├── package_metrics.rb
│   └── package_metrics/
│       ├── cli.rb               # argument parsing and commands
│       ├── parser/              # file reading and dependency extraction (Prism)
│       ├── graph/               # package graph and namespace resolution
│       ├── metrics/             # calculators: Ca, Ce, A, I, D
│       └── report/              # serialization: HTML, JSON, CSV
└── spec/
    ├── factories/               # FactoryBot factories
    ├── fixtures/                # example Ruby projects
    └── package_metrics/         # specs by component
```

### Useful commands

```sh
bundle exec rake spec       # run the suite
bundle exec rubocop         # style analysis
gem build package-metrics.gemspec
```

## Contributing

1. Fork the project.
2. Create a branch for your change (`git checkout -b feature/new-metric`).
3. Add tests (fixtures and factories where applicable) and make sure
   `bundle exec rspec` passes.
4. Open a pull request describing the added behavior.

## License

Distributed under the [MIT](LICENSE) license.
