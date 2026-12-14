---
name: clean-code
description: Applies Clean Code principles to Ruby code and reviews — intention-revealing names, small single-purpose methods, few arguments, no magic numbers or strings, command-query separation, exception-based error handling, cohesive classes, clean tests and safe refactoring. Use when writing, reviewing or refactoring Ruby code, naming things, reducing method size, removing duplication, or when the user mentions clean code, code smells, readability or maintainability.
---

# Clean Code

Based on Robert C. Martin's *Clean Code* and SOLID, applied to Ruby.

## When to use this skill

- Writing new code or reviewing a PR for readability and maintainability;
- Refactoring long methods, large classes or duplicated logic;
- Naming classes, methods, variables and constants;
- Removing magic numbers/strings and flag arguments;
- Deciding whether to extract an abstraction (DRY/KISS/YAGNI);
- Improving testability and dependency boundaries.

## Core rules at a glance

1. **Names reveal intent** — `elapsed_days`, not `d`; verbs for methods, nouns for classes.
2. **Methods do one thing** — one level of abstraction, one reason to change.
3. **Keep methods small** — target ≤ 10 lines, hard ceiling ≈ 20; nesting ≤ 2 levels.
4. **Few arguments** — 0–2 ideal; 3 needs justification; 4+ → parameter object or keyword args.
5. **No flag arguments** — `def save(notify: false)` should be two methods or two collaborators.
6. **No magic numbers or strings** — name domain values in constants; don't name trivia (`THREE = 3`).
7. **No hidden side effects** — a query returns, a command mutates (command-query separation).
8. **Errors via exceptions** — no error codes; no returning or passing `nil` as control flow.
9. **Comments explain why** — delete commented-out code; let names and tests explain what.
10. **Small, cohesive classes** — one responsibility; depend on abstractions, inject collaborators.
11. **DRY after the rule of three** — extract on the third repetition; avoid premature/wrong abstraction.
12. **KISS and YAGNI** — no speculative generality; the simplest design that passes the tests.
13. **Tests are first-class** — fast, independent, repeatable, self-validating (see `rspec-best-practices`).

### Heuristic limits

| Heuristic | Target | Escalate when |
| --- | --- | --- |
| Method length | ≤ 10 lines | > 20 lines or > 2 levels of nesting |
| Parameters | 0–2 | ≥ 3 (keyword args or parameter object) |
| Class size | one responsibility | methods split across unrelated concerns |
| Duplication | tolerate 2 copies | extract on the 3rd (rule of three) |
| Constants | one per domain value | a meaningful literal appears twice |

These are heuristics, not laws: prefer clarity and tests over line-count golf.

## Workflow

Copy this checklist when writing or reviewing code:

```
Clean Code Progress:
- [ ] 1. Read the code and its tests; identify the behavior and domain terms
- [ ] 2. Rename anything that does not reveal intent
- [ ] 3. Split methods until each does one thing at one abstraction level
- [ ] 4. Replace magic numbers/strings with meaningful constants
- [ ] 5. Reduce parameter lists (keyword args, parameter object, split methods)
- [ ] 6. Remove flag arguments, output arguments and hidden side effects
- [ ] 7. Make error paths explicit (exceptions, fail fast, no nil control flow)
- [ ] 8. Remove dead code and comments that restate the code
- [ ] 9. Move behavior to the class that owns the data; inject dependencies
- [ ] 10. Run `bundle exec rspec` and `bundle exec rubocop`; refactor in small steps
```

## Common smells → fixes

| Smell | Fix |
| --- | --- |
| `sleep(86_400)` / `if status == 3` | `SECONDS_PER_DAY` / a named enum or predicate |
| 60-line method with nested `if`s | Extract methods, then guard clauses |
| `def send(user, msg, channel, retry_on_fail, dry_run)` | Keyword args + parameter object; split flags |
| `def save(notify: false)` | `save` and `save_and_notify`, or two collaborators |
| `rescue => e; nil` | Handle the specific error, add context, re-raise |
| `user.account.subscription.plan.price` | Delegate the question to `user`; tell, don't ask |
| Commented-out code / journal comments | Delete it; version control is the journal |
| Same validation in 3 places | Extract on the third copy, not the first |
| `data`, `handle`, `process`, `manager` | Intention-revealing names (`InvoiceTotal`, `retry_payment`) |
| Class with 30 unrelated methods | Split by responsibility (SRP) |
| Test with loops and conditionals | One behavior per example; builders/factories |

## Detailed references

Load only what the task needs:

- **Names, method size, arguments, side effects, guard clauses, extraction** → [references/naming-and-functions.md](references/naming-and-functions.md)
- **Comments, formatting and error handling** → [references/comments-errors-and-formatting.md](references/comments-errors-and-formatting.md)
- **Classes, SOLID, cohesion/coupling, DRY/KISS/YAGNI, magic values** → [references/classes-and-principles.md](references/classes-and-principles.md)
- **Clean tests, refactoring catalog and code smells** → [references/tests-and-refactoring.md](references/tests-and-refactoring.md)

## Ruby idioms that support Clean Code

- `# frozen_string_literal: true` at the top of every file.
- Keyword arguments for options; `Data.define`/`Struct` for data clumps.
- Predicate methods end in `?`; mutating methods end in `!` only when a safe variant exists.
- Prefer `fetch` with a block over scattered `nil` checks for required keys.
- Service objects with a single `call` when behavior doesn't belong to a domain object.
- Configure RuboCop's `Metrics/*` cops (`MethodLength`, `ParameterLists`, `ClassLength`) as a safety net, with justified exclusions.

## Verification

- `bundle exec rspec` must stay green after every refactoring step.
- `bundle exec rubocop` (when configured) flags size and style regressions.
- For test design, use the `rspec-best-practices` skill; for packaging, `ruby-gem`.
