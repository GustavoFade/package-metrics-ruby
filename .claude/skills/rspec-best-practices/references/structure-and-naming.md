# RSpec Structure, Layout and Naming

Reference for the community [RSpec Style Guide](https://rspec.rubystyle.guide/).

## Contents

- [Whitespace and layout](#whitespace-and-layout)
- [Declaration order](#declaration-order)
- [Example group structure](#example-group-structure)
- [Example structure](#example-structure)
- [Naming](#naming)
- [Shared examples](#shared-examples)
- [Configuration](#configuration)

## Whitespace and layout

- **No blank line after a group description.** The body starts right after `describe`/`context`/`feature`.

```ruby
# bad
describe Article do

  describe '#summary' do

# good
describe Article do
  describe '#summary' do
```

- **One blank line between sibling groups.** No blank line after the last child group.
- **One blank line after `let`, `subject` and hooks**, separating setup from examples.
- **Group setup by kind:** `let`/`subject` together; `before`/`after` after a blank line, in their own block.
- **One blank line before and after each `it`/`specify`.**

## Declaration order

Inside a group, declare in this order:

1. `subject`
2. `let!` / `let`
3. `before` / `after` / `around`

```ruby
# good
subject { FactoryBot.create(:article) }
let(:user) { FactoryBot.create(:user) }

before { sign_in(user) }
after { cleanup }
```

`subject`, when used, is **always the first declaration** in the group.

## Example group structure

### Use `context` for conditions

Organize behavior by condition; each context's description starts with "when", "with" or "without".

```ruby
# bad
it 'has 200 status code if logged in' do
  expect(response).to respond_with 200
end

# good
context 'when logged in' do
  it { is_expected.to respond_with 200 }
end

context 'when logged out' do
  it { is_expected.to respond_with 401 }
end
```

### A context needs its opposite case

A lone context is usually a smell — add the matching negative case (or drop the context).

```ruby
# good
context 'when display name is present' do
  it { is_expected.to include(display_name: article.display_name) }
end

context 'when display name is not present' do
  it { is_expected.not_to include(:display_name) }
end
```

### Prefer `let` over instance variables

```ruby
# bad
before { @name = 'John Wayne' }

it 'reverses a name' do
  expect(reverser.reverse(@name)).to eq('enyaW nhoJ')
end

# good
let(:name) { 'John Wayne' }

it 'reverses a name' do
  expect(reverser.reverse(name)).to eq('enyaW nhoJ')
end
```

### Hooks

- **Omit the default scope.** `before` is already example scope; `before(:example)` is redundant.
- **Use `:context`, not `:all`,** when you need group scope: `before(:context) { ... }`.
- **Avoid `:context`-scope hooks entirely** — state leaks between examples.

## Example structure

### One expectation per example, or aggregate failures

Pick one style and use it consistently:

```ruby
# good — one expectation per example
it 'assigns a new article' do
  get :new
  expect(assigns[:article]).to be_a(Article)
end

it 'renders the new article template' do
  get :new
  expect(response).to render_template :new
end
```

```ruby
# good — multiple expectations, failures aggregated
describe 'GET new', :aggregate_failures do
  it 'assigns and renders' do
    get :new
    expect(assigns[:article]).to be_a(Article)
    expect(response).to render_template :new
  end
end
```

### Use a subject for a repeated object

```ruby
# bad
it { expect(hero.equipment).to be_heavy }
it { expect(hero.equipment).to include 'sword' }

# good
subject(:equipment) { hero.equipment }

it { expect(equipment).to be_heavy }
it { expect(equipment).to include 'sword' }
```

### Prefer a named subject

Anonymous `subject` is acceptable only when reading `is_expected`.

```ruby
# good
subject { FactoryBot.create(:article) }

it 'is not published on creation' do
  is_expected.not_to be_published
end

# better
subject(:article) { FactoryBot.create(:article) }

it 'is not published on creation' do
  expect(article).not_to be_published
end
```

### Rename subjects whose meaning changes across contexts

```ruby
# good
context 'when article has an author' do
  subject(:article) { FactoryBot.create(:article, author: user) }
end

context 'when the author is anonymous' do
  subject(:guest_article) { FactoryBot.create(:article, author: nil) }
end
```

### Don't stub the subject

Stubbing the object under test hides design problems and asserts on the stub.

```ruby
# bad
subject(:article) { Article.new }

it 'indicates an unknown author' do
  allow(article).to receive(:author).and_return(nil)
  expect(article.description).to include('by an unknown author')
end

# good
subject(:article) { Article.new(author: nil) }

it 'indicates an unknown author' do
  expect(article.description).to include('by an unknown author')
end
```

### `it` vs. `specify`

- `it` — the example has a description ("it sends an email").
- `specify` — no description, or the docstring doesn't read after "it" (`specify '#do_something is deprecated'`).
- One-line examples may use `it { is_expected.to ... }`.

### Don't generate examples with iterators

```ruby
# bad
[:new, :show, :index].each do |action|
  it 'returns 200' do
    get action
    expect(response).to be_ok
  end
end

# good
describe 'GET new' do
  it { expect(get(:new)).to be_ok }
end
```

Changing one case should not force edits to unrelated examples.

### Avoid incidental state

Assert on the change caused by the action, not on unrelated accumulated state.

```ruby
# bad
it 'publishes the article' do
  article.publish
  expect(Article.count).to eq(2)
end

# good
it 'publishes the article' do
  expect { article.publish }.to change(Article, :count).by(1)
end
```

### Apply DRY carefully

Don't extract repetition too early. Start with direct, readable examples; refactor only when the duplication is real. Duplicated but clear specs beat prematurely coupled specs.

### Avoid implicit block expectations

```ruby
# bad
subject { -> { do_something } }
it { is_expected.to change(something).to(new_value) }

# good
it 'changes something to a new value' do
  expect { do_something }.to change(something).to(new_value)
end
```

## Naming

### Context descriptions describe conditions

```ruby
# bad
context 'user logged in' do
  context 'no display name' do
    it 'shows a placeholder' do
    end
  end
end

# good
context 'when the user is logged in' do
  context 'when the display name is blank' do
    it 'shows a placeholder' do
    end
  end
end
```

### No conditionals in example descriptions

```ruby
# bad
it 'returns the display name if it is present' do
end

# good
context 'when display name is present' do
  it 'returns the display name' do
  end
end

context 'when display name is not present' do
  it 'returns nil' do
  end
end
```

### Keep descriptions short

Under 60 characters; let the body carry the detail.

### Avoid "should"

```ruby
# bad
it 'should return the summary' do
end

# good
it 'returns the summary' do
end
```

### Name methods with `.` and `#`

```ruby
# bad
describe 'the authenticate method for User' do
end

# good
describe '.authenticate' do
end

describe '#admin?' do
end
```

## Shared examples

Extract repeated behavior into `shared_examples`, included with `include_examples` or `it_behaves_like`.

```ruby
shared_examples 'a paginable resource' do
  it 'paginates the collection' do
    expect(page).to have_selector('.pagination')
  end
end

context 'when listing articles' do
  it_behaves_like 'a paginable resource'
end
```

Typical use cases: listable, paginable, searchable, filterable resources. Keep shared examples focused on behavior, not on setup details.

## Configuration

- `rspec --init` creates `.rspec` and `spec/spec_helper.rb`.
- `.rspec` — shared project options (`--color`, `--require spec_helper`).
- `.rspec-local` — machine-specific overrides; keep it out of version control.
- Disable the legacy `should` syntax:

```ruby
RSpec.configure do |config|
  config.expect_with(:rspec) { |c| c.syntax = :expect }
  config.mock_with(:rspec) { |m| m.syntax = :expect }
end
```

- Keep `verify_partial_doubles = true` (RSpec's default since 3.x) so doubles verify methods and arity.
