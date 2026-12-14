# Rails Specs

Reference for the Rails-specific sections of the community [RSpec Style Guide](https://rspec.rubystyle.guide/). Load only when specing a Rails application.

## Contents

- [Integration vs. controller tests](#integration-vs-controller-tests)
- [View specs](#view-specs)
- [Controller specs](#controller-specs)
- [Model specs](#model-specs)
- [Mailer specs](#mailer-specs)

## Integration vs. controller tests

Test models deeply and cover application behavior through integration tests. Don't add unnecessary controller-test complexity — integration specs often cover the same use cases while staying fast, and controller tests tend to duplicate coverage.

## View specs

- **Mirror `app/views`.** `spec/views` follows the same directory structure.
- **Name the file after the view**, appending `_spec.rb`: `_form.html.erb_spec.rb`.
- **Describe the view path** without `app/views`, so `render` infers it:

```ruby
# spec/views/articles/new.html.erb_spec.rb
describe 'articles/new.html.erb' do
end
```

- **Mock models** in view specs; test display behavior only, not persistence.
- **Provide controller variables with `assign`:**

```ruby
assign(:article, double(Article).as_null_object)
render
```

- **Use Capybara negative selectors:**

```ruby
# bad
expect(page).to_not have_selector('input', type: 'submit')

# good
expect(page).to have_no_selector('input', type: 'submit')
```

- **Stub view helpers on `template`:**

```ruby
allow(template).to receive(:formatted_date)
  .with(article.published_at)
  .and_return('01.01.2012')
```

- **Keep helper specs in `spec/helpers`**, separate from view specs.

## Controller specs

- **Mock models** — controller specs should not depend on real model creation.
- **Test only controller responsibilities:**
  - which methods are called;
  - assigned data (`assigns`);
  - action results (`render`, `redirect`, `flash`).

```ruby
describe 'POST create' do
  let(:article) { double(Article) }

  before { allow(Article).to receive(:new).and_return(article) }

  it 'creates a new article with the given attributes' do
    expect(Article).to receive(:new)
      .with(title: 'The New Article Title')
      .and_return(article)
    post :create, params: { article: { title: 'The New Article Title' } }
  end
end
```

- **Use contexts for outcomes**, e.g. save success vs. failure:

```ruby
context 'when the article saves successfully' do
  before { allow(article).to receive(:save).and_return(true) }

  it 'sets a flash notice' do
    post :create
    expect(flash[:notice]).to eq('The article was saved successfully.')
  end
end

context 'when the article fails to save' do
  before { allow(article).to receive(:save).and_return(false) }

  it "re-renders the 'new' template" do
    post :create
    expect(response).to render_template('new')
  end
end
```

## Model specs

- **Don't mock the model in its own spec** — test its real behavior.
- **Use real objects/unsaved instances**, created once for the group:

```ruby
describe Article do
  let(:article) { FactoryBot.create(:article) }

  it { is_expected.to be_an Article }
  it { is_expected.to be_persisted }
end
```

- **Mocking associations/child objects is acceptable** to isolate the unit under test.
- **Add a validity example** with factory attributes.
- **Assert on the specific validation error**, not only `be_valid`:

```ruby
# bad
article.title = nil
expect(article).to_not be_valid

# preferred
article.title = nil
article.valid?
expect(article.errors[:title].size).to eq(1)
```

- **One `describe` per validated attribute**, keeping failures localized.
- **Name the comparison record `another_<model>`** in uniqueness tests:

```ruby
another_article = FactoryBot.create(:article, title: article.title)
article.valid?
expect(article.errors[:title].size).to eq(1)
```

## Mailer specs

- **Mock the model**; mailers shouldn't depend on persistence:

```ruby
let(:subscriber) do
  double(Subscription, email: 'johndoe@test.com', name: 'John Doe')
end
```

- **Verify the email contract:** subject, sender, recipient and required content.

```ruby
subject(:email) do
  SubscriptionMailer.successful_registration_email(subscriber)
end

it do
  is_expected.to have_attributes(
    subject: 'Successful Registration!',
    from: ['info@your_site.com'],
    to: [subscriber.email]
  )
end

it 'contains the subscriber name' do
  expect(email.body.encoded).to match(subscriber.name)
end
```
