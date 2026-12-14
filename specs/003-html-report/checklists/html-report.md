# HTML Report Requirements Checklist: Interactive HTML Architecture Report

**Purpose**: Test the quality, clarity, completeness, and consistency of the
requirements for the HTML report before implementation. Formal release-gate
depth, covering accessibility/UX, determinism/security, CLI/configuration, and
performance.
**Created**: 2026-12-14
**Feature**: [spec.md](../spec.md) · [plan.md](../plan.md) ·
[contracts](./../contracts/)

**Note**: This checklist evaluates the requirements themselves — it does not
verify implementation behavior. Items marked `[Gap]` identify requirements that
may still need to be written; items marked `[Ambiguity]` identify wording that
may not be objectively testable.

## Requirement Completeness

- [x] CHK001 - Are all report sections and their required content enumerated,
  covering overview, metadata, ranking, diagram, table (including type counts),
  details, and skipped files? [Completeness, Spec §FR-004–FR-011, §SC-010]
- [x] CHK002 - Is the initial/empty state of the package details section (no
  package selected) specified? [Completeness, Gap]
- [x] CHK003 - Are the declared metadata fields fully enumerated, including
  paths, grouping, exclusions, thresholds, gate, tool version, and schema
  version? [Completeness, Spec §FR-010]
- [x] CHK004 - Are the skipped-file section content, ordering, and empty-state
  text specified? [Completeness, Spec §FR-011]
- [x] CHK005 - Is the embedded data block's content and its identity with the
  documented JSON export stated as a requirement, not only as a plan decision?
  [Completeness, Gap]
- [x] CHK006 - Are the document encoding, line endings, and stdout trailing
  newline requirements defined so "byte-identical" output is reproducible?
  [Completeness, Gap]
- [x] CHK007 - Are the configuration requirements for `report.title` and
  `report.output` complete, including defaults, validation, and whether they
  apply to non-HTML formats? [Completeness, Spec §FR-016]

## Requirement Clarity

- [x] CHK008 - Is "visually distinguishable" for packages above the distance
  threshold quantified as text + symbol + color rather than left open?
  [Clarity, Spec §FR-018]
- [x] CHK009 - Is "byte-identical" defined precisely (ordering, decimal
  formatting, locale, ids, no timestamps) in the requirements?
  [Clarity, Spec §FR-013]
- [x] CHK010 - Is the exact default report title specified in the requirements
  rather than only in the plan or contracts? [Clarity, Spec §FR-016,
  Assumptions]
- [x] CHK011 - Are the sorting semantics (default order, first-click direction,
  toggle, numeric vs text columns) specified? [Clarity, Spec §FR-008]
- [x] CHK012 - Are the filtering semantics (case sensitivity, substring vs exact,
  combined zone + name filters) specified? [Clarity, Spec §FR-008]
- [x] CHK013 - Are the selection semantics specified for every entry point
  (table, diagram, ranking, related link), including URL fragment and focus
  movement? [Clarity, Spec §FR-009]
- [x] CHK014 - Are the diagram's marker shapes, zone boundary equations, axes,
  ticks, and legend content specified? [Clarity, Spec §FR-006]
- [x] CHK015 - Are "clear visual hierarchy" and "readable" quantified beyond the
  4.5:1 contrast target (font sizes, spacing, zoom behavior)?
  [Ambiguity, Spec §FR-014]

## Requirement Consistency

- [x] CHK016 - Do FR-018 and SC-006 agree on the non-color-only encoding rule for
  zones and threshold statuses? [Consistency, Spec §FR-018, §SC-006]
- [x] CHK017 - Do FR-009 (dedicated details section) and the US2 acceptance
  scenarios (selection from table/diagram) align on the same interaction model?
  [Consistency, Spec §FR-009, §US2]
- [x] CHK018 - Do FR-016 and the Assumptions agree on the title and destination
  defaults and precedence? [Consistency, Spec §FR-016, Assumptions]
- [x] CHK019 - Do the single-file/no-network requirement, the browser-persisted
  theme, and determinism coexist without contradiction?
  [Consistency, Spec §FR-002, §FR-013, §FR-021]
- [x] CHK020 - Are the zone thresholds and labels in the report consistent with
  the 001 data contract and the `Package#zone` rule?
  [Consistency, Spec §FR-006, 001 §contracts/report-data.md]

## Acceptance Criteria Quality

- [x] CHK021 - Can SC-002 (100% parity across HTML, JSON, and summary) be
  objectively verified, including which values and formatting are compared?
  [Measurability, Spec §SC-002]
- [x] CHK022 - Is the test corpus for SC-005 (zero injected markup) defined,
  covering package names, paths, messages, titles, SVG text, and embedded JSON?
  [Measurability, Spec §SC-005]
- [x] CHK023 - Is the measurement method for SC-006 contrast defined (token
  pairs, both themes, tool or formula)? [Measurability, Spec §SC-006]
- [x] CHK024 - Is SC-007's measurement defined (browser, hardware class, what
  "becomes interactive" means), including the manual path when the suite has no
  browser automation? [Measurability, Gap]
- [x] CHK025 - Is SC-009 ("with scripts disabled, all packages and five metrics
  visible") unambiguous about which surfaces must remain usable?
  [Measurability, Spec §SC-009]

## Scenario Coverage

- [x] CHK026 - Is the empty-analysis flow specified for every section (overview,
  ranking, diagram, table, details, skipped files)? [Coverage, Spec §FR-019]
- [x] CHK027 - Is the no-thresholds-configured flow specified for all three
  statuses and the overview count? [Coverage, Spec §FR-018]
- [x] CHK028 - Are requirements defined for large reports beyond the time target
  (maximum file size, memory expectations)? [Coverage, Gap, Spec §SC-007]
- [x] CHK029 - Are combined sort + filter flows and all selection entry points
  covered by acceptance scenarios? [Coverage, Spec §FR-008, §FR-009]
- [x] CHK030 - Are write-failure and invalid-fragment flows specified (for
  example, permission denied, missing destination directory, or `#pkg-NNNN`
  that does not exist)? [Coverage, Gap]

## Edge Case Coverage

- [x] CHK031 - Are HTML-special characters addressed for every dynamic surface,
  including element text, attributes, SVG titles, and the embedded JSON block?
  [Edge Cases, Spec §FR-012]
- [x] CHK032 - Is behavior defined when `localStorage` is unavailable, blocked,
  full, or cleared, and is the storage scope/lifetime stated?
  [Edge Cases, Gap, Spec §FR-021]
- [x] CHK033 - Are zero-coupling packages (no dependencies and no dependents)
  required to remain listed, selectable, and plotted? [Edge Cases, Spec §US2.4]
- [x] CHK034 - Are very long package names and dependency lists required to wrap
  or scroll within their container without breaking the page?
  [Edge Cases, Spec §Edge Cases]

## Non-Functional Requirements

- [x] CHK035 - Are Ruby-side render time and output file-size targets specified
  alongside the browser-side 2-second target? [Non-Functional, Gap, Plan §V]
- [x] CHK036 - Is script-safe JSON embedding (escaping `<`, `>`, `&`, U+2028,
  U+2029) stated as a security requirement? [Non-Functional, Spec §FR-012]
- [x] CHK037 - Is a non-visual alternative for the diagram specified, beyond the
  metrics table? [Non-Functional, Spec §FR-014]
- [x] CHK038 - Are supported browsers and the required JavaScript language level
  specified? [Non-Functional, Gap]
- [x] CHK039 - Are the offline requirements complete for both `file://` and
  static servers, including the prohibition of external fonts, scripts, styles,
  and `@import`? [Non-Functional, Spec §FR-002, §FR-003, §SC-004]

## Dependencies & Assumptions

- [x] CHK040 - Is the dependency on the 001 `AnalysisResult` schema `1.0`
  documented and versioned, with the compatibility rule for additions?
  [Dependency, Spec §FR-017]
- [x] CHK041 - Is the requirement that ERB/CSS/JS templates ship inside the gem
  stated, so an installed gem can render the report?
  [Assumption, Plan §Project Structure]
- [x] CHK042 - Is the out-of-scope list explicit (historical trends, multi-page
  reports, external assets, separate frontend application, print/PDF)?
  [Assumption, Spec §Assumptions]

## Ambiguities & Conflicts

- [x] CHK043 - Does "dedicated details section" unambiguously mean one region
  updated on selection rather than one block per package?
  [Ambiguity, Spec §FR-009]
- [x] CHK044 - Is the issue-ranking length defined (all packages vs a top-N
  subset) and consistent with the terminal summary's top-5 behavior?
  [Ambiguity, Spec §FR-007]
- [x] CHK045 - Is `--report-title` behavior for non-HTML formats explicitly
  specified (ignored vs error)? [Ambiguity, Spec §FR-016, contracts/cli.md]

## Resolved Decisions (2026-12-14)

- **CHK015** — Adopted WCAG 2.1 AA text rules plus body text ≥ 16 px; recorded
  in Spec §FR-014/§SC-006 and `contracts/html-report.md`.
- **CHK024** — SC-007 is validated manually through the quickstart plus the Ruby
  `html_export` benchmark; recorded in Plan §V and `research.md` R10.
- **CHK028/CHK035** — No hard file-size gate: the benchmark measures and the
  README records the size; recorded in Plan Constraints and R10.
- **CHK030** — An unwritable destination reports `cannot write <path>: <reason>`
  on `stderr` and exits 2 without a stack trace; recorded in Spec §FR-022 and
  `contracts/cli.md`.
- **CHK032** — Theme storage is per browser origin/device; blocked, unavailable,
  or full storage falls back to a session-only toggle; recorded in
  `contracts/html-report.md` and `data-model.md`.
- **CHK038** — Supported browsers: last two major versions of Chrome, Firefox,
  Safari, and Edge, with ES5-compatible scripts; recorded in Spec Assumptions,
  Plan, and `contracts/html-report.md`.
- **CHK044** — Ranking lists at most the first 10 packages; recorded in Spec
  §FR-007, `contracts/html-report.md`, and `data-model.md`.
- **CHK006** — stdout is UTF-8 and ends with a newline; recorded in
  `contracts/cli.md`.
- **CHK005/CHK010/CHK041/CHK042/CHK045** — Resolved by the plan, contracts, and
  spec wording (embedded data, exact default title, template packaging,
  out-of-scope list including print/PDF, and `--report-title` ignored by
  non-HTML formats).

All 45 items now pass the requirements-quality gate.

## Notes

- Check items off as completed: `[x]`
- Record findings inline, linking to the spec or plan section that should change
- Items marked `[Gap]` and `[Ambiguity]` are the highest-risk release-gate items
- Traceability: every item references a spec section, plan section, contract, or
  an explicit gap marker
