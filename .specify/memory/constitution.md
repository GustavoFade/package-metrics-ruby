<!--
Sync Impact Report
==================
Version change: 1.1.0 → 1.1.1
Bump rationale: terminology alignment (PATCH). Principle II named the domain
object `AnalysisReport`; the feature 001 plan, data-model, contracts, and AGENT
guide name it `AnalysisResult`. This is a non-semantic wording fix.

Impact: plan.md, data-model.md, contracts/, and AGENT.md already use
`AnalysisResult`; no behavior, gates, or principles change.

Follow-up TODOs: none. Ratified 2026-12-14; last amended 2026-12-14.
-->

<!--
Sync Impact Report
==================
Version change: 1.0.0 → 1.1.0
Bump rationale: project-wide English standard. All artifacts were translated to
English and a normative language rule was added to "Technical Constraints and
Stack" (a material expansion of existing guidance → MINOR).

Principles (translated; unchanged in substance):
  - PRINCIPLE_1_NAME → I. Correct and Explainable Metrics (NON-NEGOTIABLE)
  - PRINCIPLE_2_NAME → II. Layered Architecture with Unidirectional Dependencies
  - PRINCIPLE_3_NAME → III. Clean Code, SOLID and Justified Design Patterns
  - PRINCIPLE_4_NAME → IV. RSpec Tests as a Behavior Contract
  - PRINCIPLE_5_NAME → V. Measured Performance, Not Assumed
  - PRINCIPLE_6_NAME → VI. Self-Contained Report and Frontend via Ruby Template Engine
  - PRINCIPLE_7_NAME → VII. Reproducible Environment with Docker

Sections added:
  - Language rule under "Technical Constraints and Stack".

Sections removed: none.

Templates verified:
  - ✅ .specify/templates/plan-template.md — Constitution Check is generic;
    no change needed.
  - ✅ .specify/templates/spec-template.md — no constitution-specific sections;
    no change needed.
  - ✅ .specify/templates/tasks-template.md — no obsolete principle references;
    no change needed.
  - ✅ .specify/templates/checklist-template.md — generic; no change needed.
  - ✅ .specify/templates/commands/*.md — directory does not exist in this project.
  - ✅ README.md — translated and aligned with the metrics, CLI, formats, and
    development workflow.

Follow-up TODOs: none. The ratification date remains the date of first adoption
(2026-12-14); last amended 2026-12-14.
-->

# PackageMetrics Constitution

## Core Principles

### I. Correct and Explainable Metrics (NON-NEGOTIABLE)

Every metric MUST follow Robert C. Martin's definitions without reinterpretation:

- **Ca** and **Ce** count distinct packages, not references: `Ca` is the number
  of outside packages that depend on the analyzed package; `Ce` is the number of
  outside packages the analyzed package depends on; dependencies internal to the
  package itself MUST NOT be counted.
- **A** is `abstract types / total types` in the package, in the interval
  `[0.0, 1.0]`.
- **I** is `Ce / (Ca + Ce)` and MUST be `0.0` when `Ca + Ce == 0`.
- **D** is `|A + I − 1|`, the distance to the main sequence `A + I = 1`.

The analysis MUST be static and deterministic: the analyzed project MUST NOT be
loaded or executed, and the same input with the same configuration MUST produce
the same graph and the same report. Every metric MUST have unit tests with
hand-calculated values and end-to-end tests over representative fixtures. Known
limitations of static analysis (dynamic dispatch, `send`, `const_get`,
`method_missing`, conditional autoload, external gem constants) MUST be
documented in the README and reflect the real behavior — never be silent. The
report MUST declare the paths, grouping, exclusions, and thresholds used in the
analysis.

**Rationale**: the entire product exists to guide architectural decisions; a
wrong or unexplainable metric is worse than no metric. Correctness and
traceability are the gem's value proposition.

### II. Layered Architecture with Unidirectional Dependencies

The analysis flow MUST remain divided into explicit layers, in the order
`CLI → Parser → Graph → Metrics → Report`, and each layer MUST expose a small,
cohesive public contract. Code dependencies MUST point in a single direction: a
layer MAY depend on the earlier layers in the flow, but NEVER on the later ones.
Domain objects (`Package`, `DependencyGraph`, `AnalysisResult`) MUST NOT depend
on CLI, I/O, or serialization. New features MUST enter as a new object in the
correct layer, not as accumulated conditionals in the CLI or in existing
classes. I/O, clock, filesystem, and configuration MUST be injected at the
edges, keeping inner layers testable without a real environment.

**Rationale**: the tool itself measures coupling and abstraction; its layers
need to be the example it recommends. Clear boundaries keep parser, graph,
metrics, and report independently evolvable and testable.

### III. Clean Code, SOLID and Justified Design Patterns

Code MUST follow Clean Code: intention-revealing names, classes and methods with
a single reason to change, few parameters, no magic numbers or strings (use
named constants), command-query separation, and errors signaled by exceptions
instead of sentinel values. SOLID principles MUST guide the structure: each
class with one responsibility, extension through composition/polymorphism
instead of editing conditionals, and dependency inversion at the edges. Design
patterns MUST be applied when a real, nameable variation point exists (for
example, report formats or grouping strategies); the pattern MUST be justified
in the plan or PR description. Speculative abstractions and layers without
concrete use MUST NOT be created (YAGNI). All code MUST pass RuboCop with no
offenses.

**Rationale**: readability and low coupling are long-term maintenance
requirements, not aesthetic preferences. Patterns without real variation only
transfer complexity to readers.

### IV. RSpec Tests as a Behavior Contract

Behavior changes MUST start with a failing spec (Red-Green-Refactor), and no new
behavior MUST be delivered without a spec. Specs MUST follow RSpec best
practices: `describe`/`context` describing scenarios, `subject` and `let` to
assemble context, expressive matchers, verifying doubles, and no dependence on
execution order. Domain objects MUST be built with FactoryBot
(`spec/factories/`), decoupling specs from the parser's internal structure.
Fixtures in `spec/fixtures/` MUST be small real Ruby projects, each isolating a
scenario (for example, cyclic dependencies, clean layers, god package), used to
validate the graph and metrics end to end. Each metric calculator and each
parser rule MUST have unit coverage; the complete CLI flow (analyze a fixture
and generate a report) MUST have an integration test. The suite MUST run with
`bundle exec rspec`, in Docker, offline, and without flakiness.

**Rationale**: tests are the executable specification of the metrics and the
primary defense against silent regressions in a static analyzer.

### V. Measured Performance, Not Assumed

Performance is a product requirement. Each file MUST be read and parsed at most
once per analysis; namespace resolution MUST be memoized per analysis; graph
construction and traversal MUST be linear in the number of vertices and edges
(`O(V + E)`); and hot paths MUST NOT contain repeated disk reads or quadratic
recomputation. Optimizations MUST be measurement-driven (`benchmark-ips`,
`stackprof`, or equivalent), and every change to parser, graph, metric
calculations, or report generation MUST include benchmark evidence when the plan
declares a performance target. A measured regression above 10% MUST be fixed or
justified in the PR. Memory MUST grow proportionally to the analyzed code,
without retaining all file contents simultaneously when that is not necessary.

**Rationale**: the analysis target is the consuming project, which can be large;
a slow or memory-hungry architecture tool stops being used in the daily workflow
and in CI.

### VI. Self-Contained Report and Frontend via Ruby Template Engine

The HTML report MUST be generated by a Ruby template engine (ERB), with embedded
CSS and JavaScript, without a CDN, remote fonts, or any network request at view
time. The file MUST open correctly via `file://` and on any static server. All
dynamic data MUST be escaped during rendering to prevent HTML injection,
including package names coming from the analyzed code. The report MUST be
responsive and readable, with a clear visual hierarchy, adequate contrast, and
keyboard navigation on interactive parts. JSON and CSV outputs MUST be stable,
documented, and derived from the same data source as the HTML. With the same
input and configuration, outputs MUST be deterministic, with stable ordering.
Markup or layout changes MUST be covered by golden-file tests.

**Rationale**: the report is the visible product for architects; self-containment
guarantees portability, and determinism guarantees reliable diffs and tests.

### VII. Reproducible Environment with Docker

The project MUST be run through Docker and Docker Compose, which are the
canonical development and CI environment. The repository MUST contain a
`Dockerfile`, a `docker-compose.yml`, and a simple Ruby example project that
exercises the gem end to end (analysis + report). The reference commands MUST
work with only Docker installed on the host: test suite, RuboCop, and an
analysis of the example project generating the report. The Ruby version
(`>= 3.1`) and dependencies MUST be pinned (`Gemfile.lock`), and the image used
locally MUST be the same one used in CI. The consuming project MUST NOT need the
tool's gems in its runtime to be analyzed.

**Rationale**: parity between the local machine, CI, and the demo eliminates
"works on my machine" and makes the README example verifiable by anyone.

## Technical Constraints and Stack

- **Language**: all project artifacts MUST be written in English — source code,
  identifiers, comments, commit messages, specs, plans, research, contracts,
  README, AGENT.md, CLI messages, terminal summaries, and report text.
- **Ruby**: `>= 3.1`, with no application framework dependency; the gem MUST
  analyze Rails projects, gems, and plain Ruby projects from source code only.
- **Parser**: Prism for AST reading. The tool MUST NOT execute the analyzed
  code.
- **Packaging**: gemspec as the single source of version, dependencies, and
  published files; the `bin/package-metrics` executable is the CLI entry point.
- **CLI**: `html`, `json`, and `csv` formats; `namespace`, `file`, and `class`
  grouping; exclusions by glob; configuration in `.package_metrics.yml`; exit
  code `1` with `--fail-above-distance` when the threshold is violated.
- **Testing and quality**: RSpec, FactoryBot, real fixtures, RuboCop, and Rake.
- **Report**: ERB with embedded assets; no external dependencies in the final
  HTML.
- **Environment**: Docker + Docker Compose and an example project versioned in
  the repository.
- **Limitations**: static-analysis limitations MUST remain documented in the
  README and be reviewed whenever the parser gains new capabilities.

## Development Flow and Quality Gates

- Every feature MUST go through spec, plan, and tasks before implementation; the
  plan MUST contain the **Constitution Check** and record justified violations
  under **Complexity Tracking**.
- The Red-Green-Refactor cycle is mandatory: first the failing spec, then the
  code that makes it pass, then the refactor with a green suite.
- Before any merge, it MUST be possible to run, through Docker Compose: a green
  RSpec suite, RuboCop with no offenses, and an analysis of the example project
  generating a report.
- Changes to parser, graph, metrics, or report MUST include fixture tests and,
  when performance is sensitive, before/after measurement evidence.
- Public behavior changes (CLI, configuration, Ruby API, output formats) MUST
  update the README and the corresponding tests in the same PR.
- Every PR MUST describe which principle was affected, how it was verified,
  and, if there is a violation, why the simpler alternative was rejected.
- Additional complexity MUST be justified; the absence of justification is
  grounds to block the merge.

## Governance

Normative words: **MUST** indicates a mandatory requirement; **MUST NOT**
indicates a prohibition; **MAY** indicates a permitted choice.

This constitution prevails over any other project practices. In case of
conflict, the constitutional principle wins and the conflicting practice MUST be
corrected.

Amendments MUST be proposed by PR, with justification, impact on dependent
artifacts (plans, specs, tasks, README), and a decision recorded in the history.
Versioning follows SemVer:

- **MAJOR**: removal or incompatible redefinition of a principle or governance
  rule.
- **MINOR**: new principle, new section, or material expansion of existing
  guidance.
- **PATCH**: clarifications, wording fixes, and non-semantic refinements.

Every plan and every PR review MUST verify compliance with this constitution.
Violations MAY only be accepted when recorded and justified in the plan's
Complexity Tracking section, with explicit approval from the maintainer. The
README is the usage and development documentation; this constitution is the
authoritative source in case of divergence. The constitution MUST be reviewed at
least once per MAJOR gem release and whenever the stack, quality flow, or
performance targets change.

**Version**: 1.1.1 | **Ratified**: 2026-12-14 | **Last Amended**: 2026-12-14
