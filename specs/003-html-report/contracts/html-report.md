# Contract — HTML Report Document

**Feature**: `003-html-report` | **Document version**: 1.0 | **Data schema**: `1.0`

The report is one UTF-8 HTML document rendered by ERB with embedded CSS and
JavaScript. It opens from `file://` and from any static server, and it issues no
network requests.

## Document skeleton

```html
<!doctype html>
<html lang="en">                       <!-- data-theme="dark" when selected -->
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>…effective title…</title>
  <style>…embedded report.css…</style>
  <script>…theme bootstrap (stored choice only)…</script>
</head>
<body>
  <a class="skip-link" href="#main">Skip to main content</a>
  <header class="report-header">
    <h1>…title…</h1>
    <p>…paths… · grouping: …</p>
    <button id="theme-toggle" type="button" aria-pressed="false">Dark mode</button>
  </header>
  <main id="main">
    <section id="overview" aria-labelledby="overview-heading">…</section>
    <section id="analysis-metadata" aria-labelledby="metadata-heading">…</section>
    <section id="ranking" aria-labelledby="ranking-heading">…</section>
    <section id="main-sequence" aria-labelledby="diagram-heading">…inline SVG…</section>
    <section id="packages" aria-labelledby="packages-heading">…table…</section>
    <section id="package-details" aria-labelledby="details-heading" aria-live="polite">…</section>
    <section id="skipped-files" aria-labelledby="skipped-heading">…</section>
  </main>
  <script id="package-metrics-data" type="application/json">…safe JSON…</script>
  <script>…embedded report.js…</script>
</body>
</html>
```

Section ids are part of the contract; all sections are always present.

## Overview (`#overview`)

| Element | Content |
|---|---|
| `#overview-packages` | `Overview.package_count` |
| `#overview-average-distance` | `Overview.average_distance`, 4 decimals |
| `#overview-above-threshold` | `Overview.packages_above_distance` (`0` when no distance threshold is configured) |
| `#overview-skipped` | `Overview.skipped_file_count` |
| `#zone-counts` | One entry per zone with label, symbol, and count |

## Analysis metadata (`#analysis-metadata`)

Definition list declaring: analyzed paths, grouping, effective excludes,
distance/afferent/efferent thresholds (or `not configured`), distance gate (or
`not set`), tool version, and data schema version.

## Issue ranking (`#ranking`)

An ordered list of the first 10 packages in `AnalysisResult.ranking` order.
Each item shows position, package name (link to `#pkg-NNNN`), distance (4
decimals), `Ca`, and `Ce`. When there are no packages, the section states that no
packages were analyzed.

## Main sequence diagram (`#main-sequence`)

- Inline `<svg id="scatter-plot" role="img" aria-labelledby="scatter-title"
  aria-describedby="scatter-desc" viewBox="0 0 640 640">`.
- `<title>` and `<desc>` describe axes, the main sequence, and the zones.
- Axes: `x = I (Instability)`, `y = A (Abstractness)`, ticks at 0.0/0.5/1.0.
- Solid main-sequence line `A + I = 1`; dashed boundary lines `A + I = 0.3` and
  `A + I = 1.7`.
- Shaded triangles mark the zone of pain (`A + I <= 0.3`) and the zone of
  uselessness (`A + I >= 1.7`).
- One marker per package: circle = adequate, triangle = pain, square =
  uselessness. Each marker is `<a href="#pkg-NNNN">` with a `<title>` containing
  name, `A`, `I`, `D`, `Ca`, `Ce`, and zone.
- A legend lists the three zones with label, symbol, and count.

## Metrics table (`#packages`)

Table with `<caption>`, `<thead>`, `<tbody>`, and `scope="col"` headers.

| Column | Source | Cell rules |
|---|---|---|
| Package | `Package#name` | Contains a native `button.package-select` (keyboard selection) |
| Types | `type_count` | Integer |
| Abstract | `abstract_type_count` | Integer |
| Ca | `afferent_coupling` | Integer |
| Ce | `efferent_coupling` | Integer |
| A | `abstractness` | 2 decimals |
| I | `instability` | 2 decimals |
| D | `distance` | 2 decimals; row marked when the distance threshold is exceeded |
| Zone | `zone` | Label + symbol + color class |
| Threshold status | `threshold_statuses` | Three badges: `D`, `Ca`, `Ce`, each with status label and symbol |

Rows:

```html
<tr id="pkg-0001" class="package-row" data-name="SimpleApp::Billing"
    data-types="2" data-abstract-types="0" data-ca="1" data-ce="1" data-a="0.0"
    data-i="0.5" data-d="0.5" data-zone="adequate"
    data-distance-exceeded="false">
```

- `data-*` values are locale-independent (`.` decimal separator, no thousands
  separators) and used only for client-side sorting/filtering. Numeric `data-*`
  values use the same two-decimal values displayed in the cells (integers are
  unformatted), so sorting agrees with what the user sees.
- Ids are sequential over the package order: `pkg-0001`, `pkg-0002`, …
- The distance threshold exceeded state is conveyed by text and symbol in the
  status badges, not only by the row class.
- When there are no packages, the body contains one row: `No packages were
  analyzed.`

Sortable headers are `<button class="sort-button" data-sort="distance">D</button>`
inside the `<th>`. The sortable columns are Package (`data-name`), Types
(`data-types`), Abstract (`data-abstract-types`), Ca (`data-ca`), Ce (`data-ce`),
A (`data-a`), I (`data-i`), D (`data-d`), and Zone (`data-zone`); the threshold
status badges are not sortable. Default order is name ascending. The first click
on a new column sorts ascending; clicking the active column toggles
ascending/descending. The active header sets `aria-sort` to `ascending` or
`descending`.

Filter controls: `#package-filter` (labelled text input, case-insensitive
substring on `data-name`) and `#zone-filter` (select: all, pain, uselessness,
adequate).

## Package details (`#package-details`)

A single region updated on selection (clarification Q3), not one block per
package. Initially it contains guidance text. On selection it shows:

- package name and `#pkg-NNNN` anchor;
- type count, abstract type count, `Ca`, `Ce`, `A`, `I`, `D` (4 decimals),
  zone, and threshold statuses;
- dependencies and dependents as link lists to the related package ids; empty
  lists show `None`;
- a link back to the table row.

Selection is triggered by the package button, a diagram marker, a ranking link,
or a related-package link. The URL fragment reflects the selection
(`#pkg-NNNN`); loading a document with a package fragment selects it when
scripts run. Without scripts the region shows the guidance text.

## Skipped files (`#skipped-files`)

Table of path, reason, and message, sorted by path. Empty state:
`No files were skipped.`

## Embedded data

`<script id="package-metrics-data" type="application/json">` contains the
compact `Report::Payload` output, identical to the JSON export (schema `1.0`).
Escaping: `<`, `>`, `&`, U+2028, and U+2029 are written as the JSON escapes
`\u003c`, `\u003e`, `\u0026`, `\u2028`, and `\u2029`. These escapes keep the
block from terminating early and preserve the decoded values, so parsing the
block yields a payload identical to the JSON export.
The client script parses this block for the details section and related links.

## Client behavior (`report.js`)

| Behavior | Rule |
|---|---|
| Sorting | Operates on existing rows; reads numeric `data-*` values; preserves `aria-sort` |
| Filtering | Hides rows that do not match name text and zone; updates a visible count |
| Selection | Fills `#package-details`; updates the fragment; moves focus to the details heading; an unknown fragment leaves the guidance state |
| Theme | Toggles `data-theme` on `<html>`, updates `aria-pressed` and button text, stores `light`/`dark` in `localStorage["package_metrics.theme"]` (per browser origin/device); when storage is unavailable, blocked, or full, the toggle works for the session without persistence |
| Safety | DOM text APIs only for user data; no `innerHTML` with dynamic content; storage access wrapped in `try/catch`; stored value validated |

The script is plain ES5-compatible JavaScript in an IIFE; no modules, no fetch,
no imports.

## Styling (`report.css`)

- CSS custom properties for both themes (`:root` light, `[data-theme="dark"]`
  dark): background, surface, text, muted text, border, accent, zone colors,
  status colors.
- Every text token pair reaches at least 4.5:1 contrast in both themes, measured
  with the WCAG 2.1 relative-luminance formula.
- WCAG 2.1 AA text rules: usable at 200% zoom, reflow at 320 px, increased text
  spacing, and body text at least 16 px.
- Supported browsers: the last two major versions of Chrome, Firefox, Safari,
  and Edge, with ES5-compatible scripts.
- Responsive from 320 px: single-column cards; the table scrolls inside a
  wrapper (`overflow-x: auto`); the page itself does not scroll horizontally.
- Visible `:focus-visible` outlines on links, buttons, and inputs.
- Zone and status colors always accompany text and a symbol.
- System font stack only; no remote fonts.

## Accessibility contract

1. Language is declared (`lang="en"`).
2. Landmarks: `header`, `main`, sections with `aria-labelledby`, skip link.
3. Table has a caption, header cells with `scope`, and sort state in `aria-sort`.
4. Every control is a native button, link, input, or select and is keyboard
   operable with a visible focus indicator.
5. The diagram has an accessible name and description; the same data is available
   in the table.
6. States are never conveyed by color alone.
7. The theme toggle exposes its state with `aria-pressed` and an updated label.

## Determinism and self-containment

- Byte-identical output for the same input and configuration; `\n` line endings;
  UTF-8; no timestamps, random ids, locale-dependent numbers, or environment-derived
  absolute paths. Analyzed paths are recorded exactly as provided.
- No `http://`, `https://`, `src=`, `@import`, external font, or network request.
- Attribute and element order is fixed by the template and view models.
- Golden file: `spec/fixtures/expected/clean_layers.html`, compared byte for
  byte by the CLI integration suite.
