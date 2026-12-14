# Conventional Commits 1.0.0

Reference for the `committing-changes` skill.
Spec: <https://www.conventionalcommits.org/en/v1.0.0/>

## Contents

- [Structure](#structure)
- [Type](#type)
- [Scope](#scope)
- [Description](#description)
- [Body](#body)
- [Footers](#footers)
- [Breaking changes](#breaking-changes)
- [Reverts](#reverts)
- [Semantic versioning](#semantic-versioning)
- [Project examples](#project-examples)

## Structure

```text
<type>[optional scope]: <description>

[optional body]

[optional footer(s)]
```

Normative points from the specification:

- Commits **MUST** be prefixed with a type, followed by optional scope,
  optional `!`, and a **required terminal colon and space**.
- The description **MUST** immediately follow the colon and space.
- A body **MAY** follow, beginning one blank line after the description.
- One or more footers **MAY** follow, beginning one blank line after the body.
- Implementations **MUST NOT** treat the units as case-sensitive, except
  `BREAKING CHANGE`, which **MUST** be uppercase.

## Type

A noun describing the kind of change. `feat` and `fix` are defined by the
specification; the rest are conventional:

| Type | Meaning | SemVer effect |
| --- | --- | --- |
| `feat` | A new feature | MINOR |
| `fix` | A bug fix | PATCH |
| `perf` | Performance improvement | none |
| `refactor` | Restructuring without behavior change | none |
| `test` | Tests only | none |
| `docs` | Documentation only | none |
| `style` | Formatting/whitespace only | none |
| `build` | Build system, dependencies, packaging | none |
| `ci` | CI configuration | none |
| `chore` | Other maintenance | none |
| `revert` | Reverts a previous commit | depends |

- `feat` **MUST** be used when the commit adds a new feature.
- `fix` **MUST** be used when the commit fixes a bug.
- Other types **MAY** be used and have no implicit SemVer effect unless they
  contain a breaking change.

## Scope

- Optional, in parentheses after the type: `fix(parser): …`.
- **MUST** be a noun describing a section of the codebase — not a ticket number
  and not a person.
- Keep the project's scope list stable; see the table in `SKILL.md`.

## Description

- Short summary of the change, immediately after `: `.
- Project style: imperative mood, lowercase, no trailing period.
- ≤ 50 characters when practical; the complete header must stay ≤ 72.

## Body

- Begins one blank line after the description.
- Free-form; any number of newline-separated paragraphs.
- Explain **why**: previous behavior, reason for the change, trade-offs,
  alternatives rejected, migration notes.
- Wrap at 72 characters.
- The diff already shows *what* changed; the body must not merely restate it.

## Footers

- Begin one blank line after the body.
- Token, then `: ` or ` #`, then the value: `Refs: #123`, `Reviewed-by: Z`.
- Tokens use `-` instead of spaces (`Acked-by`); `BREAKING CHANGE` is the sole
  exception.
- Values may contain spaces and newlines; parsing ends at the next valid footer
  token/separator pair.

Common footers:

```text
Refs: #123
Closes: #123
Reviewed-by: Name
Co-Authored-By: Claude Code <noreply@anthropic.com>
```

## Breaking changes

Indicate a breaking change in the prefix **or** in a footer:

```text
feat(api)!: remove the legacy report flag
```

```text
feat(api): remove the legacy report flag

BREAKING CHANGE: `--legacy` is no longer accepted; use `--format`.
```

- Prefix form: `!` immediately before the `:` — `feat!:` or `feat(api)!:`.
- Footer form: uppercase `BREAKING CHANGE: ` followed by a description.
- `BREAKING-CHANGE` is synonymous as a footer token.
- With `!`, the `BREAKING CHANGE:` footer **MAY** be omitted; the description
  then describes the break.
- Any type can be breaking; a breaking change maps to MAJOR.

## Reverts

The specification does not standardize revert messages; tooling commonly uses
the `revert` type and references the reverted SHAs:

```text
revert: remove the legacy report flag

Refs: 676104e, a215868
```

## Semantic versioning

| Commit | Version bump |
| --- | --- |
| `fix` | PATCH |
| `feat` | MINOR |
| Any type with a breaking change | MAJOR |
| Other types | none |

This mapping is why the types matter for a gem: release tooling and `gem bump`
can derive the next version from history.

## Project examples

```text
feat(metrics): calculate distance from the main sequence
```

```text
fix(parser): ignore constants from external gems

References to gems outside the analyzed project were being counted in Ce,
inflating efferent coupling. Only constants resolved to in-scope packages
now enter the dependency graph.

Refs: #42
```

```text
refactor(graph): extract namespace resolution from the parser
```

```text
test(metrics): cover instability when coupling is zero

I must be 0.0 when Ca + Ce is 0, according to the constitution.
```

```text
docs(readme): document static analysis limitations
```

```text
build(deps): add prism as a runtime dependency
```

```text
ci: run rubocop in the docker pipeline
```

```text
feat(cli)!: require an explicit output format

BREAKING CHANGE: omitting --format now fails instead of defaulting to html.
Use --format html, json or csv.
```

```text
revert: remove the legacy report flag

Refs: 676104e
```
