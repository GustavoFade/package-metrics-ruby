# Research — Interactive HTML Architecture Report

**Feature**: `003-html-report` | **Date**: 2026-12-14

No `NEEDS CLARIFICATION` remains. Each decision below records the choice, the
rationale, and the alternatives rejected.

## R1. Template engine, templates, and packaging

- **Decision**: Use the standard-library ERB engine. Ship three template files
  under `lib/package_metrics/report/templates/`: `report.html.erb` (document
  structure), `report.css` (embedded styles), and `report.js` (embedded
  enhancements). `HtmlExporter` reads them once per render with `File.read`
  relative to `__dir__`, renders the ERB template, and injects the CSS/JS into
  `<style>`/`<script>` blocks.
- **Rationale**: The constitution mandates ERB and a self-contained file. Keeping
  markup, styles, and scripts in separate source files keeps each readable while
  the output remains one file. Reading assets at render time avoids a global
  cache and keeps the exporter stateless.
- **Alternatives considered**: one giant ERB file (poor readability); ERB for CSS
  and JS (needless escaping/parsing); a build step or Sprockets-like pipeline
  (forbidden by the no-build constraint); runtime asset lookup outside `lib/`
  (would break installed-gem usage).
- **Consequence**: `package-metrics.gemspec` must include `lib/**/*.erb`,
  `lib/**/*.css`, and `lib/**/*.js`; a spec asserts the packaged files include
  the templates.

## R2. Static-first rendering (progressive enhancement)

- **Decision**: Render the overview, metadata, ranking, complete metrics table,
  diagram, and empty details section **on the server** (ERB). JavaScript only
  enhances: column sorting, zone/name filtering, package selection into the
  details section, and the theme toggle.
- **Rationale**: FR-015/SC-009 require the overview and every package with its
  metrics to remain readable without scripts. Static-first also makes golden
  tests meaningful and keeps the report useful when a browser blocks scripts.
- **Alternatives considered**: rendering the table entirely from embedded JSON
  (fails no-JS requirements and weakens accessibility); duplicating the details
  of every package in hidden markup (bloats the file and conflicts with the
  single "updated on selection" details section).

## R3. Single data source: `Report::Payload`

- **Decision**: Extract the payload hash currently built privately in
  `JsonExporter` into `Report::Payload.call(result)`. `JsonExporter` keeps its
  `JSON.pretty_generate` behavior; the HTML exporter embeds compact JSON from the
  same payload in a `<script type="application/json">` block.
- **Rationale**: FR-017/SC-002 require every displayed value to come from the
  same result and match JSON. One builder prevents the embedded data from
  drifting from the documented schema. The JSON golden file remains the proof
  that the extraction did not change the contract.
- **Alternatives considered**: duplicate payload construction in the HTML layer
  (drift risk); make `JsonExporter.payload` public (leaks exporter internals and
  couples the HTML layer to the JSON serializer).

## R4. Escaping and safe JSON embedding

- **Decision**: Implement `Html::Escaping.escape(value)` (replace `&`, `<`, `>`,
  `"`, `'` with entities) and `Html::Escaping.json_script(payload)` (compact
  `JSON.generate` with `<`, `>`, `&`, U+2028, and U+2029 written as the JSON
  escapes `\u003c`, `\u003e`, `\u0026`, `\u2028`, and `\u2029`, so the decoded
  payload stays identical to the JSON export). Use the helper for every dynamic
  value: package names, paths,
  messages, titles, attributes, and SVG `<title>` text.
- **Rationale**: The analyzed project controls package names, file paths, and
  error messages, so the report is an injection boundary. A local helper avoids
  the `cgi` library, whose availability is changing in newer Ruby releases, and
  gives exact control over the escaping used in golden files.
- **Alternatives considered**: `CGI.escapeHTML` (extra dependency risk and no
  script-context handling); `ERB::Util.html_escape` (available, but a dedicated
  helper also covers JSON-in-script and keeps the rule testable in isolation);
  `innerHTML` with client-side escaping (relies on every future edit doing it
  correctly); server-side sanitization libraries (unnecessary for plain text).

## R5. `A × I` diagram: deterministic inline SVG built in Ruby

- **Decision**: `Html::ScatterPlot` builds an inline SVG (640 × 640 viewBox,
  responsive width) with: axes labelled `I (Instability)` and
  `A (Abstractness)`; ticks 0.0/0.5/1.0; the main-sequence line `A + I = 1`;
  dashed boundary lines `A + I = 0.3` and `A + I = 1.7`; shaded corner triangles
  for the zones of pain (`A + I <= 0.3`) and uselessness (`A + I >= 1.7`); and
  one marker per package. Marker shape encodes the zone (circle = adequate,
  triangle = pain, square = uselessness) and color reinforces it. Each marker is
  a focusable `<a href="#pkg-NNNN">` containing a `<title>` with the package name
  and all five metrics. Coordinates round to two decimals.
- **Rationale**: SVG is static, accessible, printable, and testable without a
  browser. The boundary math is exact: with `A < 0.5` and `I < 0.5`, `distance >=
  0.7` is equivalent to `A + I <= 0.3`; with `A >= 0.5` and `I >= 0.5`, it is
  `A + I >= 1.7`. Shape + text + color satisfies the non-color-only rule
  (FR-018/SC-006).
- **Alternatives considered**: Canvas (no static/no-JS content, weak
  accessibility); a charting library (external dependency, likely CDN); an
  external SVG file (breaks self-containment); one image per point (larger file).

## R6. Light/dark theme toggle

- **Decision**: A native `<button>` in the header toggles `data-theme="dark"` on
  `<html>` and updates `aria-pressed`; CSS defines light (`:root`) and dark
  (`[data-theme="dark"]`) token sets. The choice is stored in
  `localStorage["package_metrics.theme"]` inside `try/catch`; with no stored
  value the page starts in the light theme. A tiny head script applies a stored
  dark value before the body renders.
- **Rationale**: The clarification chose a manual toggle with remembered choice.
  A native button is keyboard operable; CSS variables keep both themes in one
  stylesheet; `try/catch` keeps the page usable when storage is blocked (private
  mode, some `file://` policies).
- **Alternatives considered**: `prefers-color-scheme` only (rejected in
  clarification Q1); no persistence (contradicts the clarification); a checkbox
  styled as a switch (extra ARIA complexity for no benefit).

## R7. Determinism, ids, and formatting

- **Decision**:
  - Package order is the `AnalysisResult` order (sorted by name).
  - Row/point ids are sequential over that order: `pkg-0001`, `pkg-0002`, …
    Related links resolve through an internal name → id map.
  - Numbers: table cells use two decimals (`format("%.2f")`); details, titles,
    and chart tooltips use four decimals; the embedded payload keeps the JSON
    contract's numeric values.
  - SVG coordinates round to two decimals; no timestamps, locale-dependent
    formatting, random ids, or environment-derived absolute paths appear
    (provided paths are recorded as given).
- **Rationale**: Name-derived slugs collide and misbehave with punctuation;
  sequential ids are stable, short, and safe in fragments. Fixed formatting
  keeps golden files byte-identical (FR-013/SC-003) and avoids locale surprises.
- **Alternatives considered**: name-based fragments (collisions, escaping
  complexity); UUIDs (non-deterministic); embedding generation time (forbidden by
  determinism).

## R8. CLI and configuration integration

- **Decision**:
  - `FORMATS` adds `"html" => :html`; the special-case rejection is removed.
  - New option `--report-title TITLE`; HTML destination precedence is
    `--output` > `report.output` > `tmp/package_metrics/report.html`.
  - Title precedence is `--report-title` > `report.title` > default
    `PackageMetrics — Architecture report: <paths joined by ", ">`.
  - `report` is a mapping with allowed keys `title` and `output`; non-mapping
    values, non-string/empty values are `ConfigurationError` (exit 2); unknown
    inner keys warn in file mode and error in strict hash mode, mirroring the
    existing top-level rule. `report.output` and `report.title` apply only to the
    HTML format.
  - Empty scope: the warning stays on `stderr`, the HTML file is still written
    (FR-019), exit 0. Summary/JSON/CSV behavior is unchanged.
  - Write failure: `SystemCallError` while writing any destination is reported
    as `cannot write <path>: <reason>` on `stderr` with exit code 2, without a
    stack trace.
- **Rationale**: Keeps one `--output` semantics across formats (clarification
  Q2), reuses the existing precedence machinery, and limits behavior changes to
  the new format. The default path already exists as `CLI::DEFAULT_OUTPUT`.
- **Alternatives considered**: `report.output` for every format (changes existing
  semantics and conflicts with the README's reserved-slot wording); a separate
  `--html-output` (inconsistent with JSON/CSV); defaulting HTML to stdout (poor
  ergonomics and surprising file writes).

## R9. Accessibility and keyboard model

- **Decision**: Provide a skip link, `<header>`, `<main>`, and labelled
  `<section>` landmarks; a `<table>` with `<caption>`, `thead`, `scope="col"`,
  and sortable header buttons that update `aria-sort`; a labelled filter input;
  visible `:focus-visible` outlines; and redundant status encoding (text label +
  symbol + color). The theme toggle and every row/point selection are native
  buttons/links. The table scrolls inside a wrapper, not the page. Adopt WCAG
  2.1 AA text rules: 4.5:1 contrast, usability at 200% zoom, reflow at 320 px,
  increased text spacing, and body text >= 16 px. Support the last two major
  versions of Chrome, Firefox, Safari, and Edge with ES5-compatible scripts.
  Pairs are verified during implementation and recorded in the README/quickstart.
- **Rationale**: Matches FR-014, FR-018, FR-021 and SC-006/SC-008; native
  elements give keyboard and screen-reader behavior without custom ARIA
  emulation.
- **Alternatives considered**: div-based tables with `role="grid"` (large ARIA
  surface, easy to get wrong); mouse-only chart interaction (rejected);
  color-only zone badges (rejected in clarification Q4).

## R10. Performance and measurement

- **Decision**: Build the view model in one pass over packages and their
  dependency lists (`O(P + E)`); concatenate SVG fragments once; read the three
  templates once per render. Add an `html_export` stage to
  `spec/benchmarks/analysis_benchmark.rb` (1,000 synthetic packages) and record
  the measured render time and output size in the README. There is no hard
  file-size gate: size is measured and reported so growth is visible. SC-007's
  browser target is validated manually in the quickstart (open the example
  report and confirm it becomes interactive quickly), since the suite has no
  browser dependency.
- **Rationale**: The plan declares a performance target (SC-007), so Principle V
  requires evidence. Ruby-side render time and file size bound the browser side;
  a manual browser check avoids adding a headless-browser dependency.
- **Alternatives considered**: adding a headless browser to CI (new dependency,
  flaky, violates the offline/no-flake suite constraint); no measurement
  (violates Principle V).

## R11. Security

- **Decision**: Escape all dynamic text; embed JSON with script-safe escaping; do
  not use inline event-handler attributes (`onclick=`); the client script reads
  user data with `textContent`/DOM creation, never `innerHTML`; validate the
  stored theme value (`light`/`dark` only); issue no network requests; no
  external scripts, styles, fonts, or images.
- **Rationale**: Package names and file messages originate from the analyzed
  project and are untrusted. A single escaping helper plus DOM text APIs closes
  the injection path (FR-012/SC-005) and keeps the report portable.
- **Alternatives considered**: CSP meta tag (does not replace escaping and can
  interfere with `file://`); Trusted Types (browser-specific, unnecessary for a
  static file).

## R12. Testing and golden files

- **Decision**: Unit specs for `Payload` (parity with `JsonExporter` and
  `AnalysisResult`), `Escaping` (special characters and `</script>` corpora),
  `PackageView` (formatting, symbols, statuses, ids, link resolution),
  `ScatterPlot` (corner coordinates, zone boundaries, escaping, determinism), and
  `HtmlExporter` (sections present, default/configured title, empty scope,
  byte-identical repeated calls, no `http`/`https`/`src=` external references).
  Integration: CLI HTML golden file for `clean_layers`, `--output -`,
  `--report-title`, config precedence, empty scope, and a generated
  special-character package corpus. The CLI end-to-end spec also regenerates the
  golden file deterministically.
- **Rationale**: Golden files prove byte stability and escaping; unit specs
  localize failures. The 100% line coverage gate forces tests for empty states
  and configuration errors.
- **Alternatives considered**: snapshot testing of the whole file only (brittle
  and unhelpful on failure); browser-based assertions (new dependency).

## R13. Documentation and example

- **Decision**: Update the README HTML section (no longer "future frontend"),
  document `--format html`, `--report-title`, `report.title`, `report.output`,
  defaults, no-JS behavior, theme persistence, and limitations. Update the
  example `.package_metrics.yml` comment (report section now effective) and the
  CI example step to generate `tmp/report.html`.
- **Rationale**: Principle VI and the definition of done require public behavior
  changes to update the README and tests in the same PR.
- **Alternatives considered**: documenting after the frontend feature (violates
  the same-PR rule).
