---
name: rspec-best-practices
description: Writes and reviews RSpec specs following the community RSpec style guide — describe/context structure, subject and let, matchers, verifying doubles, FactoryBot data, shared examples and .rspec configuration. Use when writing, reviewing or refactoring RSpec tests, choosing matchers or test doubles, organizing spec files, or configuring RSpec.
---

# RSpec Best Practices

Based on the community [RSpec Style Guide](https://rspec.rubystyle.guide/).

## When to use this skill

- Writing new specs or refactoring existing ones;
- Reviewing a spec file or PR for test quality;
- Choosing between `let`, `subject`, `before` and instance variables;
- Selecting matchers or configuring test doubles;
- Setting up factory data or fixing brittle/flaky specs.

## Core rules at a glance

1. **Always `expect`, never `should`.**
2. **One behavior per example**, or multiple expectations with `:aggregate_failures`.
3. **`subject` first**, then `let`/`let!`, then hooks; never `@instance_variables`.
4. **`context` describes a condition** ("when…", "with…", "without…"), and each condition has its opposite case.
5. **Descriptions state behavior in third-person present tense**, under 60 characters, no "should", no conditionals.
6. **Name methods with `#`/`.`** (`#save`, `.find`).
7. **Prefer predicate and built-in matchers**; avoid bare `be` and `any_instance_of`.
8. **Use verifying doubles** (`instance_double`, `class_double`) and never stub the subject.
9. **Use FactoryBot with minimal data**; don't create records an example doesn't need.
10. **Isolate external I/O**: WebMock/VCR for HTTP, Timecop (or `travel_to`) for time, `stub_const` for constants.

## Workflow

Copy this checklist when writing or reviewing specs:

```
Spec Progress:
- [ ] 1. Read the unit under test and neighboring specs for conventions
- [ ] 2. Describe the class and method (`#instance_method`, `.class_method`)
- [ ] 3. Lay out the group: subject → let/let! → before/after
- [ ] 4. Split branches into contexts with contrasting conditions
- [ ] 5. Write examples: one expectation each, or :aggregate_failures
- [ ] 6. Replace raw boolean comparisons with predicate/built-in matchers
- [ ] 7. Isolate external calls with verifying doubles, WebMock/VCR, Timecop
- [ ] 8. Create only the factory data the examples need
- [ ] 9. Run `bundle exec rspec` and fix failures
- [ ] 10. Re-read against the "Common findings" table below
```

## Common findings

| Symptom | Fix |
| --- | --- |
| `expect(x).to be true` | `expect(x).to be_truthy`, or a predicate matcher (`be_published`) |
| `expect(x).to be` | Assert the value, the type, or `be_truthy` explicitly |
| `it 'returns X if logged in'` | Move the condition to `context 'when logged in'` |
| `before { @user = ... }` | `let(:user) { ... }` |
| Stubbing the object under test | Construct the subject with the desired state instead |
| `allow_any_instance_of(User)` | Use a real instance built by a factory |
| `Article.create(...)` in specs | `FactoryBot.create(:article)` |
| Creating many records for a couple of assertions | Create the minimum the behavior needs |
| Bare `double('Article')` | `instance_double('Article')` |
| `allow(Time).to receive(:now)` | `Timecop.freeze` / `travel_to` |
| Unstubbed real HTTP | `stub_request` / VCR cassette |
| Constant or class defined inside a group | `stub_const` or `Class.new(described_class)` |
| Loop generating examples over actions | One `describe`/`it` per case |
| `subject { -> { action } }` for a block matcher | `expect { action }.to change(...)` |

## Detailed references

Load only what the task needs:

- **Structure, layout, example groups, naming, shared examples, `.rspec` config** → [references/structure-and-naming.md](references/structure-and-naming.md)
- **Expectations, matchers, test doubles, time and HTTP isolation** → [references/matchers-and-doubles.md](references/matchers-and-doubles.md)
- **Test data: FactoryBot, `let`, minimal records, project fixtures vs. factories** → [references/test-data.md](references/test-data.md)
- **Rails model/view/controller/mailer specs** → [references/rails-specs.md](references/rails-specs.md)

## Topics the style guide does not cover

The guide has **no rules** for `pending`, `skip`, `focus` (`fit`/`fdescribe`) or `xit`. Don't invent style rules for them; follow project conventions. In shared code, prefer `pending` with a reason/block over committed `focus` tags.

## Verification

After changes, `bundle exec rspec` must pass. If `rubocop-rspec` is configured, run `bundle exec rubocop` — the guide aligns with its cops.
