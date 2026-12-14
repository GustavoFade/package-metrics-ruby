# Clean Tests, Refactoring and Code Smells

Reference for the `clean-code` skill, based on *Clean Code* chapters 8–17.

## Contents

- [Clean tests](#clean-tests)
- [Test design rules](#test-design-rules)
- [Refactoring](#refactoring)
- [Refactoring catalog](#refactoring-catalog)
- [Code smells catalog](#code-smells-catalog)
- [Smell → refactoring map](#smell--refactoring-map)
- [Safe refactoring workflow](#safe-refactoring-workflow)

## Clean tests

Test code is as important as production code: it is read, maintained and changed
constantly. A dirty test suite is a broken suite.

### FIRST

| Property | Meaning |
| --- | --- |
| **Fast** | Tests run quickly; slow tests don't get run. |
| **Independent** | One test doesn't set up state for another; any order works. |
| **Repeatable** | Same result in any environment, without network or wall-clock surprises. |
| **Self-validating** | Pass/fail is automatic and unambiguous; no manual inspection. |
| **Timely** | Written before or with the production code, not months later. |

### One concept per test

Each test should verify one behavior and fail for one reason. Multiple
assertions are fine when they describe the same concept (RSpec's
`:aggregate_failures`).

```ruby
# bad — three behaviors, unclear failure
it "works" do
  user = User.create(name: "Ada")
  expect(user).to be_valid
  expect(user.name).to eq("Ada")
  expect(User.count).to eq(1)
end

# good
it "is valid with valid attributes" do
  expect(build(:user)).to be_valid
end

it "keeps the given name" do
  expect(build(:user, name: "Ada").name).to eq("Ada")
end
```

### Structure: Build–Operate–Check

```ruby
it "rejects expired tokens" do
  token = build(:token, expires_at: 1.minute.ago) # build
  result = authenticator.call(token)              # operate
  expect(result).to be_rejected                   # check
end
```

### No logic in tests

Avoid loops, conditionals and computations that reimplement production logic;
they can be wrong in the same way as the code under test.

```ruby
# bad
[1, 2, 3].each { |n| expect(total(n)).to eq(n * PRICE) }

# good — explicit examples
it("charges for one item")  { expect(total(1)).to eq(PRICE) }
it("charges for two items") { expect(total(2)).to eq(PRICE * 2) }
```

### Readability

- Use domain names and builders/factories, not raw setup noise.
- Test doubles only at boundaries and only when the real collaborator is slow,
  external or non-deterministic; prefer verifying doubles (see the
  `rspec-best-practices` skill).
- Keep the test near its production code's vocabulary; a failing test should
  explain the broken behavior.

## Refactoring

Refactoring changes structure without changing behavior. It is not rewriting and
not adding features.

Rules:

1. **Tests green before you start** — no refactoring without a safety net.
2. **Small steps** — one transformation at a time, tests after each.
3. **No behavior change** — if a test fails, revert the last step.
4. **Boy Scout rule** — leave the code cleaner than you found it.
5. **Commit often** — small commits make reverting cheap.

## Refactoring catalog

| Refactoring | When it applies |
| --- | --- |
| Extract method | A block needs a name or does one thing |
| Inline method | A method is just a pass-through with a name that adds nothing |
| Extract variable | A complex expression needs a name |
| Replace temp with query | A local duplicated across methods |
| Extract class | A class has several responsibilities |
| Inline class | A class no longer earns its existence |
| Move method/field | A method uses another object's data more than its own |
| Rename | A name doesn't reveal intent |
| Introduce parameter object | A data clump travels between methods |
| Preserve whole object | Passing several fields of one object |
| Replace magic number with constant | A meaningful literal is repeated |
| Decompose conditional | A long `if` is hard to read |
| Consolidate conditional expression | Several conditions produce the same result |
| Replace nested conditional with guard clauses | Early exits improve flow |
| Replace conditional with polymorphism | The same `case` recurs on a type |
| Separate query from modifier | A method both computes and mutates |
| Replace exception with test | An exception is used for ordinary control flow |
| Introduce null object | Callers repeatedly check for `nil` |
| Remove dead code | Unused methods, parameters, branches |

## Code smells catalog

| Smell | Description |
| --- | --- |
| Long method | Too many lines, levels and concepts |
| Large class | Too many responsibilities or instance variables |
| Long parameter list | More than 3 parameters, especially flags |
| Divergent change | One class changes for many unrelated reasons |
| Shotgun surgery | One change requires edits in many classes |
| Feature envy | A method is more interested in another object's data |
| Data clumps | The same group of values travels together |
| Primitive obsession | Primitives used where a value object belongs |
| Switch statements | Repeated `case` over the same type; polymorphism needed |
| Temporary field | Instance variables used only in some paths |
| Refused bequest | A subclass ignores or overrides most of the parent |
| Message chains | `a.b.c.d` train wrecks |
| Middle man | A class only delegates everything |
| Inappropriate intimacy | Classes know too much about each other's internals |
| Speculative generality | Unused abstraction built "for the future" |
| Duplicated code | Same knowledge in multiple places |
| Dead code | Unused variables, methods, parameters, branches |
| Comments as deodorant | Comments compensating for unclear code |
| Magic numbers/strings | Unexplained literals in logic |

## Smell → refactoring map

| Smell | Refactorings |
| --- | --- |
| Long method | Extract method, decompose conditional, replace temp with query, split loop |
| Large class | Extract class, extract subclass, move method/field |
| Long parameter list | Introduce parameter object, preserve whole object, keyword args |
| Flag argument | Split method, replace with strategy/polymorphism |
| Feature envy | Move method |
| Data clumps | Introduce parameter object / value object |
| Primitive obsession | Replace primitive with value object |
| Switch statements | Replace conditional with polymorphism |
| Message chains | Hide delegate, move behavior (tell, don't ask) |
| Middle man | Remove middle man, inline class |
| Duplicated code | Extract method/class, pull up method |
| Dead code | Remove it |
| Magic numbers | Replace with named constant |

## Safe refactoring workflow

```
Refactoring Progress:
- [ ] 1. Confirm the suite is green (`bundle exec rspec`)
- [ ] 2. Name the smell and choose one refactoring from the catalog
- [ ] 3. Apply it in the smallest possible step
- [ ] 4. Run the suite; if red, revert this step
- [ ] 5. Commit the green step
- [ ] 6. Repeat until the smell is gone
- [ ] 7. Run `bundle exec rubocop` and review the diff
```

For test-writing style, use the `rspec-best-practices` skill; for gem packaging,
use `ruby-gem`.
