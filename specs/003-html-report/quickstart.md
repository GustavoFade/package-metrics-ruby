# Quickstart — Interactive HTML Architecture Report

**Feature**: `003-html-report` | **Date**: 2026-12-14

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

Acceptance: green suite, 100% line coverage over `lib/`, RuboCop with no
offenses, no network.

## 3. Generate the report

```sh
# default destination: tmp/package_metrics/report.html
docker compose run --rm app bin/package-metrics analyze examples/simple_app/lib \
  --format html

# explicit destination and title
docker compose run --rm app bin/package-metrics analyze examples/simple_app/lib \
  --format html --report-title "SimpleApp architecture" \
  --output tmp/report.html

# stdout (same semantics as JSON/CSV)
docker compose run --rm app bin/package-metrics analyze examples/simple_app/lib \
  --format html --output - > tmp/report-stdout.html
```

Acceptance: exit code 0; a single UTF-8 file; no error on `stderr` for
`examples/simple_app`.

## 4. Open it offline

Open `tmp/report.html` in a modern browser with the network disabled (or from
the filesystem via `file://`). Then:

1. Confirm the properties panel shows no errors and the **Network** tab records
   zero requests.
2. Confirm the overview, metadata, ranking (at most the first 10 packages),
   diagram, metrics table, details section, and skipped-files section are all
   present.
3. Confirm the values for `SimpleApp::Billing`, `SimpleApp::Core`,
   `SimpleApp::Customers`, and `SimpleApp::Web` match the terminal summary and
   the JSON export:

   ```sh
   docker compose run --rm app bin/package-metrics analyze examples/simple_app/lib \
     --format json --output -
   ```

4. Serve the same directory over a static HTTP server and repeat the check:
   `python3 -m http.server 8000 --directory tmp` on a host with Python (or
   `ruby -run -e httpd tmp -p 8000` where WEBrick is available), then open
   `http://localhost:8000/report.html`. Confirm the same full render and zero
   external requests. A self-contained file must behave identically from
   `file://` and from any static server.

## 5. Exercise the interactions

| Action | Expected |
|---|---|
| Click a column header | Rows reorder; header exposes `aria-sort` |
| Type in the package filter | Only matching rows remain; the visible count updates |
| Choose a zone in the zone filter | Only that zone remains |
| Click the package button (or a diagram marker/ranking link) | `#package-details` shows the package's metrics, dependencies, and dependents; the URL gains `#pkg-NNNN` |
| Activate a related package link | Details switch to that package |
| Activate the theme toggle | Page switches light/dark; button text and `aria-pressed` update |
| Reload the page | The chosen theme persists |
| Clear site data and reload | The page opens in the light theme |

## 6. Check the no-script fallback

Disable JavaScript for the page (or open it with scripts blocked). Confirm:

- the overview, metadata, ranking, complete metrics table, diagram, and skipped
  files are readable;
- the details region shows its guidance text;
- diagram markers link to their table rows.

## 7. Check configuration precedence

```sh
# using the example configuration
docker compose run --rm app bin/package-metrics analyze \
  --config examples/simple_app/.package_metrics.yml --format html \
  --output tmp/configured.html

# CLI overrides report.title and report.output
docker compose run --rm app bin/package-metrics analyze \
  --config examples/simple_app/.package_metrics.yml --format html \
  --report-title "Override" --output tmp/override.html
```

Acceptance:

- `tmp/configured.html` uses title `SimpleApp architecture` and the configured
  output path when `--output` is omitted;
- `tmp/override.html` uses `Override`, proving CLI precedence.

## 8. Check the empty scope

```sh
mkdir -p tmp/empty_scope
docker compose run --rm app bin/package-metrics analyze tmp/empty_scope --format html \
  --output tmp/empty.html
```

Acceptance: exit code 0; `stderr` warns `no Ruby files found in scope`; the file
is valid and states that no packages were analyzed.

## 9. Check escaping and determinism

```sh
# escaping corpus (package names and messages with <, >, &, quotes, </script>)
docker compose run --rm app bundle exec rspec \
  spec/package_metrics/report/html/escaping_spec.rb

# determinism: two runs, byte-identical files
docker compose run --rm app bin/package-metrics analyze examples/simple_app/lib \
  --format html --output tmp/report-a.html
docker compose run --rm app bin/package-metrics analyze examples/simple_app/lib \
  --format html --output tmp/report-b.html
cmp tmp/report-a.html tmp/report-b.html && echo "deterministic"
```

`cmp` must print nothing before `deterministic`. The golden comparison runs in
`spec/integration/cli_end_to_end_spec.rb`.

An unwritable destination must fail cleanly, without a backtrace:

```sh
docker compose run --rm app bin/package-metrics analyze examples/simple_app/lib \
  --format html --output /proc/report.html; echo "exit=$?"
```

Acceptance: a `cannot write /proc/report.html: …` message on `stderr` and
`exit=2`. The same clean failure (no backtrace, exit 2) applies to
`--format json` and `--format csv`.

## 10. Accessibility and responsiveness

1. Keyboard only: `Tab` through the skip link, theme toggle, filter controls,
   table sort buttons, package buttons, diagram markers, and related links;
   every control shows a visible focus outline.
2. With a screen reader, confirm the table announces its caption and column
   headers, and the diagram announces its title and description.
3. Resize to 320 px: the page does not scroll horizontally; the table scrolls
   inside its wrapper.
4. In both themes, check text contrast (≥ 4.5:1) with a contrast checker.
5. Zoom to 200% and apply increased text spacing; the content remains usable
   without horizontal page scrolling.
6. Use one of the last two major versions of Chrome, Firefox, Safari, or Edge
   and confirm the report behaves the same.
7. Confirm zones and statuses are readable from their text and symbols with
   colors disabled.

## 11. Benchmark the HTML export

```sh
docker compose run --rm app bundle exec ruby spec/benchmarks/analysis_benchmark.rb
```

The output includes the `html_export` stage for 1,000 synthetic packages. Record
the measured render time and file size in the README. The browser-side target
(interactive in under 2 seconds) is validated manually by opening the generated
1,000-package report with a performance panel; note the result in the PR.

## 12. Package the gem

```sh
docker compose run --rm app gem build package-metrics.gemspec
docker compose run --rm app gem specification pkg/package-metrics-*.gem files \
  | grep report/templates
```

Acceptance: the packaged file list includes `report/templates/report.html.erb`,
`report.css`, and `report.js`.

## 13. Local execution (without Docker)

```sh
bundle install
bundle exec rspec
bundle exec rubocop
bin/package-metrics analyze examples/simple_app/lib --format html --output tmp/report.html
```

Requirements: Ruby `>= 3.1`, `prism` via Bundler, and a modern browser for the
manual checks.

## References

- [spec.md](./spec.md) — behavior and success criteria
- [plan.md](./plan.md) — decisions and structure
- [data-model.md](./data-model.md) — entities and invariants
- [contracts/](./contracts/) — CLI, configuration, HTML document, public API
