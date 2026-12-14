# AGENT.md — Agent guide for PackageMetrics

This file guides agents working in this repository. It derives from the project
constitution and README; in case of conflict, the hierarchy is:

1. **Constitution**: `.specify/memory/constitution.md` (authoritative source).
2. **Specifications and plans**: `specs/<feature>/spec.md`, `plan.md`, `tasks.md`.
3. **README.md**: usage and development documentation.
4. This guide: operational synthesis for agents.

Read the constitution before planning or implementing behavior changes.

## 1. Project overview

**PackageMetrics** is a Ruby gem for static software architecture analysis. It
reads the source code of a Ruby project (without loading or executing it), builds
a dependency graph between packages from constant references and resolved
`require`/`require_relative`/`require_all` loads, and calculates Robert C.
Martin's metrics:

| Metric | Definition |
| --- | --- |
| `Ca` | Packages **outside** the analyzed package that depend on it |
| `Ce` | Packages **outside** the analyzed package that it depends on |
| `A` | Abstract types / total types in the package, in `[0.0, 1.0]` |
| `I` | `efferent_coupling / (afferent_coupling + efferent_coupling)`, and `0.0` when both are zero |
| `D` | `|abstractness + instability − 1|` (distance from the main sequence) |

The product delivers a terminal summary, a self-contained HTML report, JSON/CSV
exports, `.package_metrics.yml` configuration, and exit codes for CI.

## 2. Language and documentation

- **All project artifacts are written in English**: source code, identifiers,
  comments, commit messages, specs, plans, research, contracts, README,
  AGENT.md, CLI output, terminal summaries, and report text.
- Any public behavior change (CLI, configuration, Ruby API, output formats)
  **MUST** update the README and the tests in the same PR.
- Known static-analysis limitations **MUST** be documented in the README and
  reflect the real behavior — never silently.

## 3. Stack and environment

- **Ruby `>= 3.1`**, with no application framework. The gem analyzes Rails
  projects, gems, and plain Ruby projects from source code only.
- **Prism** for the AST. The analyzed code **MUST NOT** be executed.
- **ERB** for the report, with embedded CSS/JS.
- **RSpec + FactoryBot + real fixtures + RuboCop + Rake**.
- **gemspec** as the single source of version, dependencies, and published files;
  `bin/package-metrics` is the CLI entry point.
- **Docker + Docker Compose** are the canonical development and CI environment.
  The repository **MUST** contain `Dockerfile`, `docker-compose.yml`, and a
  simple Ruby example project that exercises the gem end to end. The local image
  **MUST** be the same one used in CI; `Gemfile.lock` **MUST** be pinned.
- Tests **MUST** run offline and without flakiness.

## 4. Required architecture

Layered flow with unidirectional dependencies:

```
CLI → Parser → Graph → Metrics → Report
```

- Each layer exposes a small, cohesive public contract.
- A layer **MAY** depend on the layers before it; **NEVER** on the ones after it.
- Domain objects (`Package`, `DependencyGraph`, `AnalysisResult`) **MUST NOT**
  depend on CLI, I/O, or serialization.
- New features enter as a **new object in the correct layer**, not as
  conditionals accumulated in the CLI or in existing classes.
- I/O, clock, filesystem, and configuration **MUST** be injected at the edges,
  keeping inner layers testable without a real environment.

Expected `lib/` structure:

```
lib/package_metrics/
├── cli.rb
├── errors.rb   # Error, ConfigurationError, PathError, AnalysisError
├── parser/     # file reading and dependency extraction (Prism)
├── graph/      # package graph, namespace resolution, grouping strategies
├── metrics/    # calculators: Ca, Ce, A, I, D
└── report/     # serialization: summary, JSON, CSV (HTML is a later frontend feature)
```

## 5. Metrics and determinism (NON-NEGOTIABLE)

- `Ca` and `Ce` count **distinct packages**, not references. Dependencies
  internal to the package itself **MUST NOT** be counted.
- The analysis **MUST** be static and deterministic: same input + same
  configuration ⇒ same graph and same report.
- The report **MUST** declare the paths, grouping, exclusions, and thresholds
  actually used.
- Every metric **MUST** have unit tests with hand-calculated values and
  end-to-end tests over representative fixtures.
- The definition of "abstract type" in Ruby is fixed in the feature 001 spec
  (FR-005): modules are abstract; classes are abstract only when they declare at
  least one abstract instance method (e.g., `NotImplementedError`) and no
  concrete public instance method; classes with only class methods are concrete.
  Changes to this rule require a spec/plan change.
- Zone classification uses `distance >= 0.7` and midpoint `0.5`:
  `abstractness < 0.5 && instability < 0.5` = pain;
  `abstractness >= 0.5 && instability >= 0.5` = uselessness; otherwise adequate.
- The scope of feature 001 (backend) excludes HTML generation; the FR-010 data
  contract feeds the frontend in a separate feature. New
  `NEEDS CLARIFICATION` items **MUST** be resolved with the user and recorded in
  the spec/plan before implementation.
- Dependency edges come from constant references and from `require`,
  `require_relative`, and `require_all` directives resolved to in-scope files;
  dynamic or unresolved loads are ignored.
- Known limitations (`send`, `const_get`, `method_missing`, conditional
  autoload, external gem constants, dynamic or ambiguous `require` paths)
  **MUST** be documented.

## 6. Code

- **Clean Code**: intention-revealing names, small methods with a single
  responsibility, few parameters, no magic numbers or strings,
  command-query separation, errors signaled by exceptions (not sentinel values).
- **SOLID**: one responsibility per class; extension through composition/
  polymorphism instead of editing conditionals; dependency inversion at the
  edges.
- **Design patterns** only for a real, nameable variation point (e.g., report
  formats, grouping strategies), justified in the plan or PR description.
- **YAGNI**: speculative abstractions and layers without concrete use
  **MUST NOT** be created.
- All code **MUST** pass RuboCop with no offenses.
- Public API documentation **MUST** use YARD docstrings (`@param`, `@return`,
  `@raise`, `@yield`, `@since`); use the `yard-documentation` skill.
- When reviewing/refactoring, use the `clean-code` skill.

## 7. Tests

- **Red-Green-Refactor** is mandatory: first the failing spec, then the code,
  then the refactor with a green suite.
- No new behavior without a spec.
- Specs follow best practices: `describe`/`context` per scenario, `subject`/
  `let`, expressive matchers, verifying doubles, order independence.
- Domain objects **MUST** be built with FactoryBot in `spec/factories/`
  (`:package`, `:dependency_graph`, `:analysis_result`, `:type_definition`,
  `:reference`).
- Fixtures in `spec/fixtures/` **MUST** be small real Ruby projects, each
  isolating one scenario (e.g., cyclic dependencies, clean layers, god package),
  used to validate the graph and metrics end to end.
- Each metric calculator and each parser rule **MUST** have unit coverage; the
  complete CLI flow (analyze a fixture and generate a report) **MUST** have an
  integration test.
- When writing specs, use the `rspec-best-practices` skill.

## 8. Performance

- Each file **MUST** be read and parsed at most once per analysis.
- Namespace resolution **MUST** be memoized per analysis.
- Graph construction and traversal **MUST** be `O(V + E)`.
- Hot paths **MUST NOT** contain repeated disk reads or quadratic recomputation.
- Optimizations **MUST** be measurement-driven (`benchmark-ips`, `stackprof`, or
  equivalent). If the plan declares a performance target, the PR **MUST**
  include before/after benchmark evidence.
- A measured regression above **10%** **MUST** be fixed or justified in the PR.
- Memory **MUST** grow proportionally to the analyzed code, without retaining
  every file's contents when that is not necessary.
- Use the `ruby-performance` skill to measure and optimize.

## 9. Report and outputs

- HTML generated by **ERB**, with embedded CSS/JS: **no CDN, remote fonts, or
  any network request** at view time.
- **MUST** open via `file://` and on any static server.
- All dynamic data **MUST** be escaped (including package names coming from the
  analyzed code) to prevent HTML injection.
- **MUST** be responsive and accessible: clear visual hierarchy, adequate
  contrast, and keyboard navigation.
- JSON and CSV **MUST** be stable, documented, and derived from the same data
  source as HTML.
- Outputs **MUST** be deterministic, with stable ordering.
- Markup/layout changes **MUST** be covered by golden-file tests.

## 10. Development flow and quality gates

1. Every feature goes through **spec → plan → tasks** before implementation
   (Spec Kit in `.specify/` and `specs/`).
2. The plan **MUST** contain a **Constitution Check** and record justified
   violations under **Complexity Tracking**.
3. Before any merge, through Docker Compose:
   - RSpec suite green;
   - RuboCop with no offenses;
   - analysis of the example project generating a report.
4. Changes to parser, graph, metrics, or report **MUST** include fixture tests
   and, when performance is sensitive, measurement evidence.
5. Public behavior changes **MUST** update the README and tests in the same PR.
6. Every PR **MUST** describe which principle was affected, how it was verified,
   and, if there is a violation, why the simpler alternative was rejected.
7. Additional complexity **MUST** be justified; without justification, the merge
   is blocked.
8. Commits **MUST** be atomic and follow Conventional Commits
   (`<type>(<scope>): <imperative description>`), with messages in **English**.
   Use the `committing-changes` skill.

## 11. Security and sensitive actions

- Project hooks in `.claude/settings.json` + `.claude/hooks/` block reading/
  writing `.env`, credentials, and private keys, and deny destructive commands.
  **Do not try to bypass, disable, or edit these hooks to run a blocked
  action.**
- `gem push`, `gem yank`, `rake release`, npm/cargo publishing, and
  `git push --force` require explicit user confirmation — publishing is public
  and irreversible.
- Never read, print, copy, or transmit secrets. Ask the user for the non-secret
  values you need.
- Do not commit `.env`, credentials, keys, or generated artifacts.

## 12. Project skills

Skills live in `.claude/skills/`; invoke them when the task matches:

| Skill | Use when |
| --- | --- |
| `ruby-gem` | Creating/structuring the gem, gemspec, executables, build, and publishing |
| `rspec-best-practices` | Writing/reviewing specs, matchers, doubles, test data |
| `clean-code` | Reviewing/refactoring code, names, method size, smells |
| `ruby-performance` | Profiling, measuring, reducing allocations, tuning GC/YJIT, N+1 |
| `committing-changes` | Splitting changes, writing/reviewing commits, cleaning history, lint |
| `yard-documentation` | Writing/reviewing YARD comments, tags, types, and generating docs |

## 13. Reference commands

Installation and quality:

```sh
bundle install
bundle exec rspec
bundle exec rake spec
bundle exec rubocop
gem build package-metrics.gemspec
```

Analysis:

```sh
package-metrics analyze lib/
package-metrics analyze lib/ --format html --output tmp/architecture.html
package-metrics analyze lib/ --format json --output tmp/metrics.json
package-metrics analyze lib/ --fail-above-distance 0.7
package-metrics analyze --config .package_metrics.yml
```

Canonical environment (once the Docker files required by the constitution
exist):

```sh
docker compose run --rm app bundle exec rspec
docker compose run --rm app bundle exec rubocop
docker compose run --rm app bin/package-metrics analyze examples/<project> \
  --format html --output tmp/report.html
```

## 14. Definition of Done

- [ ] Spec/plan/tasks updated when behavior changed.
- [ ] Specs first (Red-Green-Refactor); suite green.
- [ ] RuboCop with no offenses.
- [ ] README and tests updated for public changes.
- [ ] Scenario fixtures and CLI integration test where applicable.
- [ ] Determinism verified (same input ⇒ same output).
- [ ] Static-analysis limitations reflected in the README.
- [ ] Before/after benchmark when the plan requires a performance target.
- [ ] HTML report self-contained, escaped, and accessible; golden tests updated.
- [ ] Commits atomic, conventional, and in English.
- [ ] Docker Compose quality gates executable in CI.
