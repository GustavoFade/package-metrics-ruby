# Quickstart — Architectural Analysis Backend

**Feature**: `001-analysis-backend` | **Date**: 2026-12-14

This walkthrough validates the feature after implementation. The canonical
environment is Docker Compose (constitution VII); equivalent local commands are
listed at the end.

## 1. Start the environment

```sh
docker compose build
docker compose run --rm app bundle install
```

`Gemfile.lock` is versioned, and the image is the same one used in CI
(`ruby:3.3-slim`).

## 2. Run the quality gates

```sh
docker compose run --rm app bundle exec rspec
COVERAGE=true docker compose run --rm app bundle exec rspec
docker compose run --rm app bundle exec rubocop
```

Acceptance criteria: green suite, 100% line coverage over `lib/` (SimpleCov
gate), RuboCop with no offenses, no network.

## 3. Analyze the example project

The repository includes `examples/simple_app/`, a small Ruby project with known
packages and dependencies.

```sh
# terminal summary (default output)
docker compose run --rm app bin/package-metrics analyze examples/simple_app/lib

# JSON on stdout
docker compose run --rm app bin/package-metrics analyze examples/simple_app/lib \
  --format json --output -

# CSV to a file
docker compose run --rm app bin/package-metrics analyze examples/simple_app/lib \
  --format csv --output tmp/simple_app.csv

# CI gate: exit code 1 if any package has D > 0.7
docker compose run --rm app bin/package-metrics analyze examples/simple_app/lib \
  --fail-above-distance 0.7
```

Expected summary output: packages `SimpleApp::Billing`, `SimpleApp::Core`,
`SimpleApp::Customers`, and `SimpleApp::Web`, with `Ca`, `Ce`, `A`, `I`, `D`, and
zone. Exact values are verified by the golden files in
`spec/fixtures/expected/`.

## 4. Use configuration

```sh
cp examples/simple_app/.package_metrics.yml .package_metrics.yml
docker compose run --rm app bin/package-metrics analyze --config .package_metrics.yml
```

The file follows [contracts/configuration.md](./contracts/configuration.md). The
CLI takes precedence over it:

```sh
docker compose run --rm app bin/package-metrics analyze \
  --config .package_metrics.yml --grouping file
```

## 5. Check the thresholds

```sh
docker compose run --rm app bin/package-metrics analyze examples/simple_app/lib \
  --thresholds --threshold-distance 0.7 \
  --threshold-afferent 20 --threshold-efferent 20
```

Only `--fail-above-distance` changes the exit code; the other thresholds are
informational.

## 6. Use the Ruby API

```ruby
require "package_metrics"

result = PackageMetrics.analyze("examples/simple_app/lib")

result.packages.each do |package|
  puts format(
    "%-28s Ca=%d Ce=%d A=%.2f I=%.2f D=%.2f (%s)",
    package.name,
    package.afferent_coupling,
    package.efferent_coupling,
    package.abstractness,
    package.instability,
    package.distance,
    package.zone
  )
end

puts PackageMetrics::Report::JsonExporter.call(result)
```

Full contract in [contracts/public-api.md](./contracts/public-api.md).

## 7. Edge cases to validate manually

| Scenario | How to validate | Expected result |
|---|---|---|
| Empty scope | analyze a directory without `*.rb` | warning on `stderr`, empty result, exit 0 |
| File with invalid syntax | fixture `spec/fixtures/projects/invalid_files` | file appears in `skipped_files`, analysis continues |
| Nonexistent path | `analyze path/that/does/not/exist` | error 2 |
| HTML format | `--format html` | error 2 with a scope message |
| Determinism | run twice with `--format json --output -` | identical outputs |
| Cycles | fixture `cyclic_dependencies` | no infinite loop; correct counts |

## 8. Benchmark (on demand)

```sh
docker compose run --rm app bundle exec ruby spec/benchmarks/analysis_benchmark.rb
```

Target: 1,000 Ruby files in under 60 s on a common development computer (SC-006).
The benchmark is not part of the default suite.

## 9. Local execution (without Docker)

```sh
bundle install
bundle exec rspec
bundle exec rubocop
bin/package-metrics analyze examples/simple_app/lib
```

Requirements: Ruby `>= 3.1` and the `prism` gem installed via Bundler.

## References

- [spec.md](./spec.md) — behavior and success criteria
- [plan.md](./plan.md) — decisions and structure
- [data-model.md](./data-model.md) — entities and invariants
- [contracts/](./contracts/) — API, CLI, configuration, and data
