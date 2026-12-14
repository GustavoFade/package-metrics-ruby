# Requirements Quality Checklist: Architectural Analysis Backend

**Purpose**: Validate completeness, clarity, consistency, and measurability of the backend
requirements before and during PR review. Each item evaluates the **requirements text**,
not the implementation.
**Created**: 2026-12-14
**Feature**: [spec.md](../spec.md)
**Depth**: Standard | **Audience**: Reviewer (PR) | **Focus**: metrics/analysis, contracts
and CLI, determinism/performance

## Functional Requirements and Scope

- [x] CHK001 Is the boundary between this backend delivery and the future HTML frontend explicit? [Completeness, Spec §Assumptions]
- [x] CHK002 Are the supported output modes (summary, JSON, CSV) and their defaults enumerated without ambiguity? [Completeness, Spec §FR-009, §FR-011, §Assumptions]
- [x] CHK003 Is the expected behavior when requesting the out-of-scope HTML format specified? [Coverage, Gap]
- [x] CHK004 Is the mandatory scope of the P1 story clearly separated from P2/P3? [Clarity, Spec §User Scenarios]
- [x] CHK005 Is "does not load or execute the analyzed code" expressed as a verifiable constraint? [Measurability, Spec §FR-001]

## Metrics and Analysis Semantics

- [x] CHK006 Are `Ca` and `Ce` defined by distinct packages, with self-dependency exclusion unambiguous? [Clarity, Spec §FR-004]
- [x] CHK007 Is the zero-denominator case for `I` explicitly specified? [Clarity, Spec §FR-006]
- [x] CHK008 Are the formula and valid range of `D` explicitly specified? [Clarity, Spec §FR-007]
- [x] CHK009 Are the method forms that count toward concreteness (`attr_*`, reopenings, visibility) specified or explicitly delegated to the plan? [Completeness, Spec §FR-005; Plan §Research 4]
- [x] CHK010 Are the zone names and objective classification thresholds defined together? [Completeness, Spec §FR-008; Plan §Research 7]
- [x] CHK011 Is the numeric precision/rounding rule for outputs specified? [Clarity, Gap]
- [x] CHK012 Are types without methods, anonymous types, `Struct.new`, and `Class.new` explicitly classified? [Coverage, Spec §Edge Cases]
- [x] CHK013 Is the "modules are abstract" rule consistent between FR-005 and the edge cases? [Consistency, Spec §FR-005]

## Graph, Grouping, and Resolution

- [x] CHK014 Are the `namespace`, `file`, and `class` grouping semantics all fully specified? [Completeness, Spec §FR-002; Plan §Research 5]
- [x] CHK015 Is the package name for types declared at the root defined? [Clarity, Gap]
- [x] CHK016 Is the dependency rule between parent and child namespaces specified? [Coverage, Gap]
- [x] CHK017 Are the resolution of relative/absolute constants and the discard of unresolved/external constants defined? [Clarity, Spec §FR-003; Plan §Research 3]
- [x] CHK018 Are `require`, `include`/`extend`, and superclass references explicitly inside or outside the graph? [Coverage, Gap]

## Configuration and CLI

- [x] CHK019 Are the configuration file format and default filename specified? [Completeness, Spec §FR-012, §Assumptions]
- [x] CHK020 Are the glob and base-path semantics of exclusions defined? [Clarity, Spec §FR-014]
- [x] CHK021 Is CLI precedence over configuration defined for scalar and list options, including additive versus replacement? [Consistency, Spec §FR-013; contracts/configuration.md]
- [x] CHK022 Are the three configurable thresholds and their gate-versus-status behavior distinguished without ambiguity? [Clarity, Spec §FR-015, §FR-016]
- [x] CHK023 Are the exit codes for success, threshold violation, and usage/configuration error specified? [Completeness, Spec §FR-015; contracts/cli.md]
- [x] CHK024 Are the `stdout` and `stderr` responsibilities for results, warnings, and errors specified? [Clarity, contracts/cli.md]

## Data Contract and Exports

- [x] CHK025 Is the minimum field set of the data contract enumerated? [Completeness, Spec §FR-010]
- [x] CHK026 Are the ranking size and tie-breaking criteria specified? [Clarity, Spec §FR-010]
- [x] CHK027 Is the data schema versioning policy documented? [Completeness, Gap]
- [x] CHK028 Are JSON and CSV required to derive from the same source and carry the same values? [Consistency, Spec §FR-011, §SC-003]
- [x] CHK029 Are the CSV delimiter, quoting, list separator, and encoding specified? [Clarity, contracts/report-data.md]

## Determinism, Performance, and Reliability

- [x] CHK030 Does the determinism requirement explicitly exclude timestamps and environment-dependent paths? [Clarity, Spec §SC-004; Plan §Research 8]
- [x] CHK031 Is the performance target tied to a reference environment or measurement method? [Measurability, Spec §SC-006]
- [x] CHK032 Is "one read and one parse per file" expressed as a requirement or explicitly delegated to the plan? [Completeness, Plan Technical Context]
- [x] CHK033 Are warnings and empty-scope behavior defined for every class of invalid input? [Coverage, Spec §FR-019, §Edge Cases]
- [x] CHK034 Is the behavior defined when all discovered files are skipped? [Coverage, Gap]

## Dependencies, Assumptions, and Traceability

- [x] CHK035 Are the limitations of dynamic analysis explicitly documented as assumptions? [Assumption, Spec §Assumptions]
- [x] CHK036 Is there traceability from each functional requirement to at least one acceptance scenario or contract section? [Traceability, Gap]
- [x] CHK037 Is the divergence from the README's HTML default explicitly recorded? [Consistency, Spec §Assumptions]

## Acceptance Criteria and Measurability

- [x] CHK038 Are all success criteria objectively measurable without implementation knowledge? [Measurability, Spec §Success Criteria]
- [x] CHK039 Does SC-009 have a concrete field list that allows verifying a "complete contract"? [Measurability, Spec §SC-009]
- [x] CHK040 Are the P1 acceptance scenarios independent of P2/P3 features? [Consistency, Spec §User Scenarios]

## Notes

- `[x]` = does not need a user decision: it is already resolved in the spec, plan, or
  contracts, or is a direct consequence of an existing decision.
- All requirements decisions were resolved on 2026-12-14:
  - **CHK010 — zone threshold**: `distance >= 0.7` and midpoint `0.5`;
    `abstractness < 0.5 && instability < 0.5` = pain;
    `abstractness >= 0.5 && instability >= 0.5` = uselessness; otherwise adequate.
  - **CHK018 — load dependencies**: `require`, `require_relative`, and `require_all`
    resolved to in-scope files enter the graph alongside `include`/`extend` and
    superclass references; dynamic or ambiguous loads are ignored.
- Items marked `[Gap]` point to requirements that must be made explicit in the spec or
  formally delegated to the plan/contracts before implementation; they are not product
  decisions.
- This checklist does not replace acceptance tests; it evaluates the quality of the
  requirements text.
