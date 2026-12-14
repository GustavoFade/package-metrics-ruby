# RSpec Matchers, Doubles and Isolation

Reference for the community [RSpec Style Guide](https://rspec.rubystyle.guide/).

## Contents

- [Expectation syntax](#expectation-syntax)
- [Choose the right matcher](#choose-the-right-matcher)
- [Custom matchers](#custom-matchers)
- [Verifying doubles](#verifying-doubles)
- [Test-double anti-patterns](#test-double-anti-patterns)
- [Time](#time)
- [HTTP requests](#http-requests)
- [Constants and classes in example groups](#constants-and-classes-in-example-groups)

## Expectation syntax

Always use `expect`; configure RSpec to reject `should` (see [structure-and-naming.md](structure-and-naming.md#configuration)).

```ruby
# bad
response.should respond_with_content_type(:json)

# good
expect(response).to respond_with_content_type(:json)
```

## Choose the right matcher

### Predicate matchers

```ruby
# bad
expect(article.published?).to be true

# good
expect(article).to be_published

# even better, with a subject
it { is_expected.to be_published }
```

### Built-in matchers over raw booleans

```ruby
# bad
expect(article.title.include?('a lengthy title')).to be true

# good
expect(article.title).to include 'a lengthy title'
```

Built-ins express intent and produce better failure messages.

### Avoid bare `be`

```ruby
# bad — passes for anything except nil/false
expect(article.author).to be

# good
expect(article.author).to be_truthy
expect(article.author).not_to be_nil
expect(article.author).to be_an(Author)
```

### Matcher libraries

Use Shoulda Matchers and similar libraries for common domain assertions:

```ruby
# bad
article.title = nil
article.valid?
expect(article.errors[:title]).to contain_exactly('Article has no title')

# good
expect(article).to validate_presence_of(:title)
  .with_message('Article has no title')
```

## Custom matchers

Extract frequently repeated assertion logic into a matcher; this reduces duplication and yields domain-specific failure messages.

```ruby
# bad
json = JSON.parse(response.body).with_indifferent_access
expect(json[:celsius]).to eq 30

# good
expect(response).to include_json(celsius: 30)
```

## Verifying doubles

Prefer verifying doubles — they raise if the stubbed method doesn't exist or the arity is wrong.

```ruby
# instance double: verifies instance methods of Article
article = instance_double('Article')
allow(article).to receive(:author).and_return(nil)

# object double: verifies against a specific object
article = object_double(Article.new, valid?: true)

# partial double: verify the method exists on the real class
allow(Article).to receive(:find).with(5).and_return(article)

# class double: verifies class methods
notifier = class_double('Notifier')
expect(notifier).to receive(:notify).with('suspended as')
```

Keep `config.mock_with(:rspec) { |m| m.verify_partial_doubles = true }` enabled (the default). Use doubles mainly in isolated unit tests; let integration tests use real collaborators.

**Never stub the subject** — build it with the state you need instead:

```ruby
# bad
allow(article).to receive(:author).and_return(nil)

# good
subject(:article) { Article.new(author: nil) }
```

## Test-double anti-patterns

### `any_instance_of`

```ruby
# bad
allow_any_instance_of(User).to receive(:name).and_return('Tweedledee')

# good
allow(user).to receive(:name).and_return('Tweedledee')
```

`allow_any_instance_of`/`expect_any_instance_of` usually signal excessive complexity and behave ambiguously with call counts.

### Implicit block expectations

```ruby
# bad
subject { -> { do_something } }
it { is_expected.to change(something).to(new_value) }

# good
it 'changes something to a new value' do
  expect { do_something }.to change(something).to(new_value)
end
```

## Time

Don't stub `Time` or `Date`. Use `Timecop` (guide recommendation) or, in Rails, `ActiveSupport::Testing::TimeHelpers#travel_to`:

```ruby
# bad
allow(Time).to receive(:now).and_return(current_time)

# good — Timecop
Timecop.freeze(time) do
  expect(time_with_offset).to eq 2.days.from_now
end

# good — Rails
travel_to(time) do
  expect(time_with_offset).to eq 2.days.from_now
end
```

## HTTP requests

Never hit real external services. Use WebMock and/or VCR:

```ruby
stub_request(:get, 'https://api.example.com/users')
  .to_return(status: 401, body: fixture('401.json'))
```

Tests must stay deterministic and offline. Assert on the stubbed interaction or on the code's response to it.

## Constants and classes in example groups

Constants declared inside a `describe` block leak into the global namespace across examples.

```ruby
# bad
describe SomeClass do
  CONSTANT_HERE = 'leaks globally'
end

# good
before do
  stub_const('CONSTANT_HERE', 'only during this example')
end

# good — anonymous class
let(:foo_class) do
  Class.new(described_class) do
    def double_that
      some_base_method * 2
    end
  end
end
```
