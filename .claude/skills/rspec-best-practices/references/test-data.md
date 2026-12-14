# Test Data in RSpec

Reference for the community [RSpec Style Guide](https://rspec.rubystyle.guide/), adapted to this project's conventions.

## Contents

- [FactoryBot over fixtures](#factorybot-over-fixtures)
- [This project: fixtures vs. factories](#this-project-fixtures-vs-factories)
- [`let` and `let!`](#let-and-let)
- [Create only what the test needs](#create-only-what-the-test-needs)
- [Factory hygiene](#factory-hygiene)
- [Setup checklist](#setup-checklist)

## FactoryBot over fixtures

Use FactoryBot for test data in integration specs; avoid `Model.create(...)` and Rails fixtures.

```ruby
# bad
subject(:article) do
  Article.create(title: 'Piccolina', author: 'John Archer')
end

# good
subject(:article) { FactoryBot.create(:article) }
```

Factories are explicit, overridable per example, and don't hide global state.

## This project: fixtures vs. factories

The word "fixture" means two different things here — keep them separate:

- **`spec/fixtures/`** — small Ruby projects used as **input for the analyzer**
  (e.g. `spec/fixtures/clean_layers/lib/...`). These are corpora, not Rails test
  fixtures. They're read by the parser and asserted against.
- **`spec/factories/`** — FactoryBot factories that build **domain objects**
  (`:package`, `:class_metric`, `:dependency_graph`, `:analysis_report`) so specs
  don't depend on parser internals.

When testing the parser or the end-to-end analysis, point the analyzer at a fixture
directory. When testing calculators and report builders, build objects with factories.

## `let` and `let!`

- Use `let` for values reused across examples — it is lazy and memoized per example.
- Use `let!` when a record must be persisted even if the example never references
  it directly (e.g. setting up the "other records" side of a query).

```ruby
# good
let(:tree) { Tree.new(1 => 2, 2 => 3, 2 => 6) }

it 'finds shortest path' do
  expect(dijkstra.shortest_path(tree, from: 1, to: 6)).to eq([1, 2, 6])
end

it 'finds longest path' do
  expect(dijkstra.longest_path(tree, from: 1, to: 6)).to eq([1, 2, 3, 4, 5, 6])
end
```

- Don't overuse `let` for primitives that appear once — a local variable or literal is clearer.
- Never use instance variables in place of `let` (see [structure-and-naming.md](structure-and-naming.md#prefer-let-over-instance-variables)).

## Create only what the test needs

```ruby
# good — only 3 records for a top-2 query
describe '.top' do
  subject { described_class.top(2) }

  before { FactoryBot.create_list(:user, 3) }

  it { is_expected.to have(2).items }
end
```

Excess records slow the suite and obscure intent. When a test needs a "second
record" (e.g. uniqueness), name it for its role: `another_article`.

## Factory hygiene

- Keep factories minimal and valid by default.
- Add traits for meaningful variations instead of overriding many attributes inline.
- Prefer `build`/`build_stubbed` when persistence isn't required.
- Assert that factory-built models are valid so broken factories are caught:

```ruby
subject(:article) { FactoryBot.create(:article) }

it 'is valid with valid attributes' do
  expect(article).to be_valid
end
```

- Use sequences for unique fields (emails, names) and associations for required
  related records, rather than creating them ad hoc in each spec.

## Setup checklist

- [ ] Data comes from FactoryBot (or explicit literals), not `Model.create`.
- [ ] Only the records the behavior needs are created.
- [ ] Repeated data lives in `let`; `let!` only when persistence itself matters.
- [ ] Fixtures under `spec/fixtures/` are used as analyzer input, not as test data.
- [ ] Each factory produces a valid object.
