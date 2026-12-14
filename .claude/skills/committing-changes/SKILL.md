---
name: committing-changes
description: Makes atomic, Conventional Commits written in English — one logical change per commit, `<type>(<scope>): <description>` headers, imperative mood, why-focused bodies, breaking-change markers and footers. Use when committing changes, splitting a mixed working tree, writing or reviewing commit messages, amending or reordering local history, or configuring commit linting.
---

# Committing Changes

Based on [Conventional Commits 1.0.0](https://www.conventionalcommits.org/en/v1.0.0/)
and [Chris Beams' seven rules](https://cbea.ms/git-commit/).

## When to use this skill

- Committing changes or reviewing a commit message;
- The working tree mixes unrelated changes and must be split;
- Deciding the commit type/scope for a change;
- Marking a breaking change or adding footers (issues, attribution);
- Cleaning up local history with fixups, amend or autosquash;
- Setting up commit-message linting.

## Non-negotiables

1. **English only** — commit messages are written in English, even though the
   README, product text and reports are in Portuguese.
2. **Atomic** — one coherent, self-contained logical change per commit. It
   builds, tests pass, and it can be reverted on its own.
3. **Semantic header** — `<type>(<scope>): <description>`. The type is
   mandatory; the scope is optional.
4. **Imperative mood** — the description completes "If applied, this commit
   will …". Write `add`, `fix`, `remove`, not `added`/`fixes`/`fixing`.
5. **Lowercase description, no trailing period** — `feat(parser): ignore
   external constants`, not `Feat(parser): Ignore external constants.`
6. **Header ≤ 72 characters** (hard), description ≤ 50 when practical.
7. **Body explains why**, not how: previous behavior, reason, trade-off.
   Separate it from the header with one blank line; wrap at 72 characters.
8. **Breaking changes** use `!` after the type/scope and/or a
   `BREAKING CHANGE:` footer — never hide a break behind a `feat`/`fix`.
9. **Never commit secrets or generated artifacts** (`.env`, credentials, keys,
   `pkg/`, `tmp/`, coverage). Project hooks also block secret access.
10. **Do not rewrite shared history.** Amend/rebase only commits that have not
    been pushed to a shared branch.

## Commit type

| Type | Use when |
| --- | --- |
| `feat` | Adds a new capability (MINOR release) |
| `fix` | Fixes a bug (PATCH release) |
| `perf` | Improves performance without changing behavior |
| `refactor` | Restructures code without changing behavior |
| `test` | Adds or fixes tests only |
| `docs` | Documentation only (README, comments, specs) |
| `style` | Formatting/whitespace only (no behavior) |
| `build` | Build system, gemspec, Gemfile, dependencies |
| `ci` | CI configuration and pipelines |
| `chore` | Maintenance that is none of the above |
| `revert` | Reverts a previous commit (reference the SHA) |

Decision shortcuts:

- Behavior changed? `feat` (new) or `fix` (broken).
- Same behavior, different structure? `refactor`.
- Same behavior, faster? `perf`.
- Only tests? `test`. Only docs? `docs`. Only formatting? `style`.
- Dependency or packaging change? `build`. Pipeline change? `ci`.
- Anything else with no product effect? `chore`.

## Scopes in this project

Scopes are optional but recommended. Use lowercase nouns:

| Scope | Area |
| --- | --- |
| `cli` | `bin/package-metrics`, argument parsing, commands |
| `parser` | File discovery, Prism AST, dependency extraction |
| `graph` | Packages, namespaces, edges, dependents |
| `metrics` | `Ca`, `Ce`, `A`, `I`, `D` calculators |
| `report` | HTML, JSON and CSV generation |
| `config` | `.package_metrics.yml` and precedence |
| `hooks` | `.claude/hooks` and `.claude/settings.json` |
| `deps` | Gemspec, Gemfile, lockfile |
| `spec` | Spec Kit artifacts in `specs/` and `.specify/` |

Do not invent a scope for a one-off change; omitting it is fine.

## Workflow

```
Commit Progress:
- [ ] 1. Inspect: `git status`, `git diff`, `git diff --staged`
- [ ] 2. Group changed files/hunks by intent (one intent per commit)
- [ ] 3. Split mixed changes with `git add -p`, `git stash push -p` or `git reset -p`
- [ ] 4. Verify the increment: focused specs, then the full suite when risky; RuboCop
- [ ] 5. Compose `type(scope): imperative description` + why-focused body
- [ ] 6. Add footers (Refs, BREAKING CHANGE, attribution) when applicable
- [ ] 7. Commit; repeat for the next logical change
- [ ] 8. Review `git log --oneline -n 10` before pushing
- [ ] 9. Clean local history with fixup + `git rebase -i --autosquash` if needed
```

## Message template

```text
<type>(<scope>): <imperative, lowercase description>

Explain the previous behavior and why it changes. Mention trade-offs,
constraints or alternatives rejected. Wrap lines at 72 characters.

Refs: #123
Co-Authored-By: Claude Code <noreply@anthropic.com>
```

The attribution footer is added when an agent authored the commit, using the
line configured for the session.

## Good vs. bad

| Bad | Why | Good |
| --- | --- | --- |
| `fix stuff` | No type, no intent | `fix(parser): ignore external gem constants` |
| `Update files` | Vague, capitalized, no type | `docs(readme): document static analysis limitations` |
| `feat: added parser and fixed tests and formatted code` | Three changes in one commit; past tense | Three commits: `feat(parser): …`, `test(parser): …`, `style: …` |
| `feat(metrics): add Ce.` | Trailing period | `feat(metrics): add efferent coupling calculation` |
| `refactor: change Ca and add new report` | Mixes refactor and feature | Split into `refactor(metrics): …` + `feat(report): …` |
| `fix: update version to 0.2.0` | Version bump is not a fix | `chore(release): bump version to 0.2.0` |
| `feat: remove output format option` (breaking) | Hidden break | `feat(cli)!: require explicit output format` + footer |

## Detailed references

Load only what the task needs:

- **Atomic commits, splitting changes, pre-commit checks, local history** → [references/atomic-commits.md](references/atomic-commits.md)
- **Full Conventional Commits spec, types, scopes, footers, breaking changes** → [references/conventional-commits.md](references/conventional-commits.md)
- **Message craft (Chris Beams), imperative mood, linting tools** → [references/message-craft-and-tooling.md](references/message-craft-and-tooling.md)

## Verification

```sh
git log --oneline -n 10
git show --stat HEAD
git status
```

If commitlint is configured, it runs on `commit-msg`. Otherwise, at minimum
check type, scope, imperative mood, length and language before committing.

## Sources

- Conventional Commits 1.0.0: <https://www.conventionalcommits.org/en/v1.0.0/>
- Chris Beams, "How to Write a Git Commit Message": <https://cbea.ms/git-commit/>
- commitlint: <https://commitlint.js.org/>
- commitlint rules: <https://commitlint.js.org/reference/rules.html>
- Atomic commits and conventional commits: <https://nicolas-jourdan.medium.com/atomic-commits-conventional-commits-the-missing-discipline-in-your-git-workflow-47a612ad8236>
- git add (interactive staging): <https://git-scm.com/docs/git-add>
- Rewriting history (rebase/fixup): <https://git-scm.com/book/en/v2/Git-Tools-Rewriting-History>
