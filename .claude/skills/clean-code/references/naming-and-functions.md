# Names and Functions

Reference for the `clean-code` skill, based on *Clean Code* chapters 2–3.

## Contents

- [Meaningful names](#meaningful-names)
- [Method names](#method-names)
- [Functions should be small](#functions-should-be-small)
- [One level of abstraction](#one-level-of-abstraction)
- [Arguments](#arguments)
- [Flag arguments](#flag-arguments)
- [Output arguments](#output-arguments)
- [Side effects and command-query separation](#side-effects-and-command-query-separation)
- [Guard clauses and conditionals](#guard-clauses-and-conditionals)
- [Extraction patterns](#extraction-patterns)
- [Ruby idioms](#ruby-idioms)

## Meaningful names

### Reveal intent

A name should answer why it exists, what it does and how it is used.

```ruby
# bad
d = 30
the_list = accounts.reject(&:closed?)

# good
elapsed_days = 30
active_accounts = accounts.reject(&:closed?)
```

### Avoid disinformation

Do not call something a `list` when it is a hash, or `user_list` when it is
singular. Do not use names that differ only subtly.

```ruby
# bad — the names suggest different things, but mean the same
ProductData
ProductInfo

# good
Product
ProductAttributes
```

### Meaningful distinctions

Avoid noise words (`Info`, `Data`, `Manager`, `Processor`, `Helper`) unless they
carry real meaning. `get_active_account` and `get_active_accounts` must actually
differ.

```ruby
# bad
InvoiceManager.new(invoice).process_data

# good
InvoiceRenderer.new(invoice).call
```

### Pronounceable and searchable

```ruby
# bad
genymdhms = Time.now
MAX = 7

# good
generation_timestamp = Time.now
MAX_RETRY_ATTEMPTS = 7
```

Single-letter names are acceptable only as short local loop indices; even then
prefer meaningful names in non-trivial blocks.

### Avoid encodings

No type prefixes, no Hungarian notation, no `str_`/`int_` suffixes. Ruby's types
are visible at use sites; the name should carry domain meaning instead.

```ruby
# bad
str_name = "Ada"
i_count = 3

# good
name = "Ada"
retry_count = 3
```

### Classes are nouns, methods are verbs

```ruby
class InvoiceTotal; end
def calculate_total; end
def send_receipt; end
```

Ruby accessors are `attr_reader`/`attr_writer`; prefer `total` over `get_total`.
Predicates answer yes/no and end in `?` (`published?`). Bang methods signal
mutation only when a non-bang counterpart exists (`save` / `save!`).

### One word per concept

Pick one term per concept and use it everywhere: `fetch` or `retrieve` or `get`,
not all three. Do not reuse one word for different concepts.

### Add context when needed

```ruby
# ambiguous
state = "CA"

# clear
address_state = "CA"
```

Do not add gratuitous context (`PackageMetricsPackageMetricsParser`); use
namespaces instead (`PackageMetrics::Parser`).

## Method names

- Say what the method does, not how: `retry_payment`, not `loop_and_sleep`.
- Describe the effect: `remove_unused_dependencies` beats `cleanup`.
- Keep names at the same abstraction level: `calculate_total` may call
  `sum_line_items` and `apply_tax`; it must not inline SQL.
- A name that needs a comment is usually a bad name.

## Functions should be small

The first rule of functions is that they should be small; the second rule is that
they should be smaller than that.

```ruby
# bad — too long, too many levels
def render_invoice(invoice)
  subtotal = 0
  invoice.items.each do |item|
    if item.taxable?
      subtotal += item.price * (1 + item.tax_rate)
    else
      subtotal += item.price
    end
  end
  if invoice.customer.vip?
    subtotal = subtotal * 0.9
  end
  "#{invoice.customer.name}: #{format('%.2f', subtotal)}"
end

# good — named steps
def render_invoice(invoice)
  "#{invoice.customer.name}: #{format('%.2f', total_for(invoice))}"
end

def total_for(invoice)
  subtotal = invoice.items.sum { |item| line_total(item) }
  invoice.customer.vip? ? subtotal * VIP_DISCOUNT : subtotal
end

def line_total(item)
  item.taxable? ? item.price * (1 + item.tax_rate) : item.price
end
```

Guidelines:

- Target ≤ 10 lines; treat 20 as a hard ceiling.
- Blocks (`if`, `while`, `each`) should be one line — usually a method call.
- Indentation should not exceed two levels; extract or use guard clauses.
- A function should fit on one screen and be readable top-down.

## One level of abstraction

Every statement in a method should sit at the same conceptual level.

```ruby
# bad — high-level orchestration mixed with low-level string work
def publish(article)
  article.status = :published
  article.published_at = Time.now
  Article.where(status: :published).order(published_at: :desc).limit(10)
    .map { |a| "#{a.title} (#{a.published_at.iso8601})" }
end

# good
def publish(article)
  article.publish!
  recent_headlines
end

def recent_headlines
  Article.published.most_recent.limit(HEADLINE_LIMIT).map(&:headline)
end
```

Mixing levels forces the reader to constantly zoom in and out.

## Arguments

- 0 arguments is ideal; 1–2 is good; 3 needs justification; 4+ should become a
  parameter object or keyword arguments.
- Arguments are harder than locals: they must be read, remembered and kept in
  sync.
- Prefer keyword arguments for booleans/options.

```ruby
# bad
def create_user(name, email, admin, send_welcome, locale)

# good
def create_user(name, email, admin: false, send_welcome: true, locale: "en")
end

# better when the data travels together
UserDraft = Data.define(:name, :email, :locale)
def create_user(draft, admin: false, send_welcome: true)
```

## Flag arguments

A boolean parameter announces that the method does more than one thing.

```ruby
# bad
def render(invoice, draft: false)
  draft ? render_draft(invoice) : render_final(invoice)
end

# good
def render(invoice)
  InvoiceTemplate.final.render(invoice)
end

def render_draft(invoice)
  InvoiceTemplate.draft.render(invoice)
end
```

## Output arguments

Avoid mutating a parameter to return a result; return the value instead.

```ruby
# bad
def append_item(items, item)
  items << item
end

# good
def with_item(items, item)
  items + [item]
end
```

Mutating an argument should be the method's stated purpose (`sort!`,
`merge!`), never a hidden side effect.

## Side effects and command-query separation

A function promises one thing; hidden side effects break that promise.

```ruby
# bad — a "check" that also starts a session
def check_password(user, password)
  return false unless user.authenticate(password)
  session[:user_id] = user.id
  true
end

# good
def valid_password?(user, password)
  user.authenticate(password)
end

def sign_in(user)
  session[:user_id] = user.id
end
```

**Command-query separation:** a query returns a value and has no side effects; a
command changes state and returns nothing meaningful. Don't do both.

```ruby
# bad — mutates and returns
def pop_and_log(stack)
  stack.pop.tap { |value| log(value) }
end

# good
def pop(stack) = stack.pop
def log_popped(value) = log(value)
```

Temporal coupling is also a side effect: `initialize_session` then
`load_user` must be called in order — hide the order behind one method or a
factory.

## Guard clauses and conditionals

Flatten nested conditionals with early returns.

```ruby
# bad
def discount_for(user)
  if user
    if user.active?
      if user.vip?
        0.2
      else
        0.05
      end
    end
  end
end

# good
def discount_for(user)
  return 0.0 unless user&.active?

  user.vip? ? 0.2 : 0.05
end
```

Prefer polymorphism over repeated type/status switches:

```ruby
# bad
def fee(payment)
  case payment.type
  when :card then payment.amount * CARD_FEE
  when :wire then WIRE_FEE
  else 0
  end
end

# good — each payment type knows its fee
class CardPayment
  def fee
    amount * CARD_FEE
  end
end

class WirePayment
  def fee
    WIRE_FEE
  end
end
```

## Extraction patterns

| Pattern | When |
| --- | --- |
| Extract method | A block needs a name or does one thing |
| Extract variable | A complex expression deserves a name |
| Replace temp with query | A local is recomputed/copied in several methods |
| Decompose conditional | `if` branches are long; name the condition and branches |
| Replace conditional with polymorphism | The same `case`/`if` recurs on a type |
| Introduce parameter object | Arguments always travel together |
| Preserve whole object | Passing many fields of one object; pass the object |
| Split loop | One loop computes unrelated things |
| Replace magic literal with constant | A meaningful value appears twice |

Extract until each method does one thing and its name says what it does — but
stop before the extraction stops carrying meaning.

## Ruby idioms

- Use keyword arguments for options and optional behavior.
- Use `Data.define`/`Struct` for small value objects and data clumps.
- Prefer `each_with_object`, `sum`, `filter_map` over manual accumulators.
- Use `fetch` with a block for required values; don't scatter `nil` checks.
- Use `&.` deliberately; it often hides missing data that should fail fast.
- Keep `rescue` bodies to one line or extract an error-handling method.
- A method ending in `!` must have a non-bang counterpart or be conventionally
  destructive (`sort!`); don't use `!` for "important".
