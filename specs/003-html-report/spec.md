# Feature Specification: Interactive HTML Architecture Report

**Feature Branch**: `003-html-report`
**Created**: 2026-12-14
**Status**: Draft
**Input**: User description: "Now let's build the frontend display part in Ruby; read the README and the constitution to know more. It is to generate an HTML report."

## Clarifications

### Session 2026-12-14

- Q: How should the report switch between light and dark color schemes? → A: With a manual toggle inside the report; the user's choice is remembered in the browser, and light is the initial scheme.
- Q: Should the HTML format accept `--output -` to write to standard output? → A: Yes, with the same semantics as the summary, JSON, and CSV formats.
- Q: Where should a selected package's dependency and dependent details appear? → A: In a dedicated details section on the same page, updated on selection and reachable by anchor navigation.
- Q: How should zones and threshold statuses be communicated? → A: Redundantly, through a textual label, a distinct symbol per state, and color as reinforcement — never color alone.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - Generate a self-contained report with one command (Priority: P1)

As an architect, after analyzing a Ruby project I want to generate a single HTML
file I can open in any browser and share with my team, so I can review the
metrics of every package without installing anything else or connecting to a
server.

**Why this priority**: it is the visible product of the tool. The backend already
produces the complete dataset; the HTML report is what turns the metrics into an
artifact people can read, discuss, and archive.

**Independent Test**: run the analysis over the example project requesting an
HTML report, open the resulting file from the filesystem with the network
disabled, and verify that the overview and every package with `Ca`, `Ce`, `A`,
`I`, `D`, and zone are present and match the terminal summary and JSON export.

**Acceptance Scenarios**:

1. **Given** a completed analysis, **When** the user requests the HTML format,
   **Then** a single self-contained HTML file is written to the chosen
   destination (or the default report path when none is given).
2. **Given** the generated file, **When** it is opened directly from the
   filesystem with no network access, **Then** it renders completely, with no
   external fonts, stylesheets, scripts, or other requests.
3. **Given** the report, **Then** it shows an overview (packages analyzed,
   average distance, packages above the distance threshold, counts per zone,
   skipped files) and a metrics table with every package and its five metrics
   and zone.
4. **Given** the same analysis exported as HTML, JSON, and terminal summary,
   **Then** the values shown are identical in all three outputs.
5. **Given** a project with no packages in scope, **When** the report is
   generated, **Then** the file is still valid and states explicitly that no
   packages were analyzed.

---

### User Story 2 - Explore the main sequence and dependencies (Priority: P2)

As an architect, I want to see the packages positioned on the `A × I` main
sequence and inspect the dependencies of each package, so I can pinpoint designs
that are too stable and concrete (zone of pain) or abstract and unused (zone of
uselessness) and understand what causes the coupling.

**Why this priority**: the metrics table already answers "how much"; the diagram
and dependency details answer "where" and "why", which is the core of the
architectural diagnosis. It builds directly on the P1 report.

**Independent Test**: generate a report for a fixture with packages in different
zones, verify each package is plotted at its abstractness/instability
coordinates, that the main-sequence line and zone areas are identifiable, and
that selecting a package reveals its dependencies and dependents.

**Acceptance Scenarios**:

1. **Given** packages with known metrics, **When** the report is opened,
   **Then** each package appears in the `A × I` diagram at coordinates that
   correspond to its abstractness and instability, with the main sequence line
   `A + I = 1` and the zones of pain and uselessness identifiable.
2. **Given** the metrics table, **When** the user sorts by any metric column or
   filters by zone or package name, **Then** the rows reorder or filter
   consistently with the displayed values.
3. **Given** the report, **Then** a ranking of the packages with the highest
   distance from the main sequence is presented as the priority review list.
4. **Given** a package selected in the table or diagram, **Then** its
   dependencies and dependents are shown; packages that have no coupling are
   still listed with their metrics.
5. **Given** the report with embedded interactivity unavailable, **Then** the
   overview and the complete metrics table remain readable.

---

### User Story 3 - Configure and automate the report (Priority: P3)

As a maintainer running analyses in CI and across different projects, I want to
configure the report title and destination and rely on a deterministic output,
so the report fits each project and can be diffed and published automatically.

**Why this priority**: it turns the report into an automatable deliverable, but
the report is already useful without configuration.

**Independent Test**: generate two reports with the same input and configuration
and confirm they are byte-identical; set the report title and destination through
the configuration file and confirm they are applied, then override them on the
command line and confirm precedence.

**Acceptance Scenarios**:

1. **Given** a configuration file with a report title and output path, **When**
   the HTML format is requested without those options on the command line,
   **Then** the configured title and path are used.
2. **Given** a configuration file and conflicting command-line options, **Then**
   the command line prevails.
3. **Given** any report, **Then** it declares the analyzed paths, grouping,
   exclusions, thresholds, and tool version actually used.
4. **Given** the same input and configuration, **When** the report is generated
   twice, **Then** the two files are byte-identical.
5. **Given** files skipped during analysis, **Then** the report lists them with
   their respective reasons.

---

### Edge Cases

- **Empty analysis**: the report is generated successfully, states that no
  packages were analyzed, and does not fail.
- **Package names containing HTML-special characters** (`<`, `>`, `&`, quotes):
  they are displayed literally, never interpreted as markup.
- **Very long package names or dependency lists**: the layout remains usable;
  long content wraps or scrolls inside its own container without breaking the
  page.
- **Large projects (around 1,000 packages)**: the report stays responsive when
  opened and does not grow without bound.
- **No thresholds configured**: statuses are shown as not configured instead of
  as violations; packages are never flagged as exceeding a threshold that does
  not exist.
- **Screens from phone width to desktop**: content remains readable without
  horizontal scrolling of the page itself.
- **Keyboard-only navigation**: all interactive elements (sorting, filtering,
  package selection) are reachable and operable, with visible focus.
- **Interactivity unavailable**: the overview and metrics table remain readable
  as static content.
- **Repeated generation**: no timestamp or environment-dependent value makes two
  identical analyses differ.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The command line MUST accept the HTML report format alongside the
  existing summary, JSON, and CSV formats, writing to the destination given by
  the output option or to a documented default report path. When the output is
  `-`, the report MUST be written to standard output, with the same semantics as
  the other formats.
- **FR-002**: The report MUST be a single self-contained HTML file generated by
  a Ruby template engine, with embedded styles and scripts, no remote fonts, no
  content delivery network, and zero network requests when viewed.
- **FR-003**: The report MUST open correctly both from the local filesystem
  (`file://`) and from any static web server.
- **FR-004**: The report MUST present an overview with the number of packages,
  average distance, packages above the distance threshold (`0` when no distance
  threshold is configured), counts per zone, and the number of skipped files.
- **FR-005**: The report MUST present a metrics table listing every package in
  scope with type count, abstract type count, `Ca`, `Ce`, `A`, `I`, `D`, zone,
  and threshold statuses for the distance and coupling metrics.
- **FR-006**: The report MUST present an `A × I` diagram plotting every package,
  with the main sequence `A + I = 1` and the zones of pain and uselessness
  identifiable.
- **FR-007**: The report MUST present the issue ranking ordered by distance from
  the main sequence, using the same ordering as the analysis result, and listing
  at most the first 10 packages as the priority review list.
- **FR-008**: The report MUST allow sorting the metrics table by package name,
  by any numeric metric column (type count, abstract type count, `Ca`, `Ce`,
  `A`, `I`, `D`), and by zone, and filtering it by zone and by package name.
- **FR-009**: The report MUST allow selecting a package to view its dependencies
  and dependents in a dedicated details section on the same page, updated on
  selection and reachable by anchor navigation; selecting a related package MUST
  navigate to that package's details.
- **FR-010**: The report MUST declare the analyzed paths (recorded exactly as
  provided by the user), grouping, exclusions, effective thresholds, distance
  gate, tool version, and data schema version.
- **FR-011**: The report MUST list files skipped during analysis with their
  reasons and messages.
- **FR-012**: All dynamic text — including package names, paths, and messages
  originating from the analyzed code — MUST be escaped during rendering so it
  cannot inject markup or scripts.
- **FR-013**: The report MUST be deterministic: the same input and configuration
  MUST produce byte-identical files, with stable ordering, no timestamps, and no
  environment-derived absolute paths. Analyzed paths are reported exactly as
  provided; the report never resolves them against the working directory, home
  directory, or any other environment location.
- **FR-014**: The report MUST be responsive and accessible: it MUST meet WCAG
  2.1 AA for text, including a contrast ratio of at least 4.5:1, usability at
  200% zoom, reflow at 320 pixels without horizontal page scrolling, and support
  for increased text spacing; body text MUST be at least 16 pixels; and it MUST
  provide a clear hierarchy, semantic structure, and keyboard operation of every
  interactive control in both light and dark color schemes.
- **FR-015**: The overview and the complete metrics table MUST remain readable
  when embedded scripts do not run.
- **FR-016**: The report title and destination MUST be configurable through the
  configuration file, with command-line options prevailing, and documented
  defaults when neither is provided.
- **FR-017**: Every value in the report MUST come from the same analysis result
  used by the summary, JSON, and CSV outputs, without recalculating metrics.
- **FR-018**: Zones and threshold statuses MUST be communicated redundantly —
  through a textual label, a distinct symbol per state, and color as
  reinforcement — never through color alone. Packages that exceed the configured
  distance threshold MUST be distinguishable from those within it, and
  unconfigured thresholds MUST be reported as not configured.
- **FR-019**: An empty analysis MUST produce a valid report that explicitly
  states that no packages were analyzed.
- **FR-020**: Public behavior changes introduced by the report (new format,
  options, configuration keys, and defaults) MUST be documented in the README
  and covered by tests, including golden-file tests for the rendered markup.
- **FR-021**: The report MUST provide a manual, keyboard-operable control to
  switch between light and dark color schemes, MUST remember the user's choice
  locally in the browser without any network request, and MUST open in the light
  scheme when no choice has been made.
- **FR-022**: If an output destination cannot be written (for example, a
  permission error or an invalid directory), for any format, the command MUST
  report the failure on standard error and exit with code `2`, without a stack
  trace.

### Key Entities

- **HTML report**: the self-contained document generated from an analysis result;
  it contains the overview, metrics table, main-sequence diagram, issue ranking,
  package dependency details, execution metadata, and skipped files.
- **Report configuration**: the user-provided title and destination, whether from
  the configuration file or the command line, with defined precedence and
  defaults.
- **Report metadata**: the analyzed paths, grouping, exclusions, thresholds, gate,
  tool version, and schema version declared inside the report.
- **Package presentation**: the per-package view built from the existing analysis
  data — name, type counts, five metrics, zone, dependencies, and dependents.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A user can generate and open the HTML report for an analyzed
  project with a single command and a browser, in under one minute after the
  analysis completes.
- **SC-002**: 100% of the values displayed in the report match the JSON export
  and the terminal summary for the same analysis.
- **SC-003**: 100% of repeated generations with the same input and configuration
  produce byte-identical files.
- **SC-004**: The report renders fully with the network disabled, issuing zero
  external requests, both from the filesystem and from a static server.
- **SC-005**: Zero occurrences of injected markup in a test corpus of package
  names and messages containing HTML-special characters.
- **SC-006**: Every interactive control is operable using only the keyboard; text
  maintains a contrast ratio of at least 4.5:1 and the page remains usable at
  200% zoom and with increased text spacing in both the light and dark
  color-scheme presentations; and every zone and threshold status is identifiable
  from its text and symbol alone, without relying on color.
- **SC-007**: A report for a project with 1,000 packages opens and becomes
  interactive in under 2 seconds on a common development computer.
- **SC-008**: The page remains usable without horizontal scrolling at a width of
  320 pixels, and the metrics table remains fully readable at desktop width.
- **SC-009**: With scripts disabled, 100% of packages and their five metrics are
  still visible in the report.
- **SC-010**: 100% of the report's overview, table, diagram, ranking, dependency
  details, metadata, and skipped-file sections are present for any non-empty
  analysis.

## Assumptions

- The report is a **single page**; the analysis result covers one run, so
  historical trends are out of scope.
- HTML generation is opt-in through the report format; the terminal summary
  remains the default output. The current behavior of rejecting the HTML format
  is replaced by this feature.
- The default report destination follows the existing export convention under
  `tmp/package_metrics/`, and the default title identifies the tool and the
  analyzed paths when no title is configured.
- The report consumes the established analysis data contract unchanged; no new
  metric or graph capability is introduced.
- Interactivity is delivered inside the single file and does not require an
  application server, build step, or third-party runtime.
- All report text and user-facing messages are in English, per the project
  constitution.
- The report is a backend deliverable of the gem rendered through a Ruby
  template engine; no separate frontend application, package manager, or asset
  pipeline is part of this feature.
- The report targets the last two major versions of Chrome, Firefox, Safari, and
  Edge, with embedded scripts compatible with ES5.
- Print/PDF export is out of scope; the report remains printable from the
  browser using the standard print function.
