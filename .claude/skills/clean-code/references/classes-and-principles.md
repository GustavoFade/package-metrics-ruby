# Classes, SOLID and Design Principles

Reference for the `clean-code` skill, based on *Clean Code* chapters 9–12 and SOLID.

## Contents

- [Class organization and size](#class-organization-and-size)
- [Cohesion](#cohesion)
- [SOLID](#solid)
- [Coupling and the Law of Demeter](#coupling-and-the-law-of-demeter)
- [Objects vs. data structures](#objects-vs-data-structures)
- [Data clumps and primitive obsession](#data-clumps-and-primitive-obsession)
- [Magic numbers and strings](#magic-numbers-and-strings)
- [DRY, KISS and YAGNI](#dry-kiss-and-yagni)
- [Composition and inheritance](#composition-and-inheritance)
- [Service objects](#service-objects)

## Class organization and size

- Public API first, then private helpers in call order.
- Keep instance variables at the top; one responsibility per class.
- A class should be small by **responsibilities**, not line count. The class name
  should describe its single responsibility; if the name needs "and", split it.

```ruby
# bad — parses, validates, persists and renders
class InvoiceManager
end

# good
InvoiceParser
InvoiceValidator
InvoiceRepository
InvoiceRenderer
```

## Cohesion

A class has high cohesion when its methods use most of its instance variables.
Low cohesion usually means it contains several unrelated classes.

```ruby
# low cohesion — methods touch disjoint state
class Report
  def total = @invoice.total
  def send_email = @mailer.deliver
  def export_pdf = @pdf.render
end
```

Split into `InvoiceReport`, `ReportMailer`, `ReportExporter`. A method that uses
only one collaborator is a candidate to move to that collaborator.

## SOLID

### Single Responsibility Principle (SRP)

A class should have one reason to change. Separate concerns that change for
different reasons (parsing vs. persistence vs. presentation).

### Open/Closed Principle (OCP)

Open for extension, closed for modification. Add behavior with new classes or
strategies instead of editing a growing `case`.

```ruby
# bad — every new format edits this method
def render(report, format)
  case format
  when :html then render_html(report)
  when :json then render_json(report)
  end
end

# good — register a renderer per format
RENDERERS.fetch(format).render(report)
```

### Liskov Substitution Principle (LSP)

Subtypes must be usable wherever the supertype is expected. Do not override a
method with a stricter precondition or a different contract; prefer composition
when behavior diverges.

### Interface Segregation Principle (ISP)

Clients should not depend on methods they don't use. In Ruby, keep public APIs
small in your domain classes; avoid "god objects" exposing 30 methods.

### Dependency Inversion Principle (DIP)

Depend on abstractions, not concretions. Inject collaborators instead of
constructing them inside the class.

```ruby
# bad
class ReportJob
  def call = PDFRenderer.new.render(report)
end

# good
class ReportJob
  def initialize(renderer: PDFRenderer.new)
    @renderer = renderer
  end

  def call = @renderer.render(report)
end
```

Constructor injection makes tests and substitutions trivial; use factories or
dependency containers at the composition root.

## Coupling and the Law of Demeter

A method should talk to friends, not strangers. Avoid "train wrecks":

```ruby
# bad — reaching through three objects
user.account.subscription.plan.price

# good — ask the object that owns the knowledge
user.monthly_price
```

**Tell, don't ask:** move behavior to the object holding the data instead of
querying it and deciding outside.

```ruby
# bad
if account.balance >= amount
  account.balance -= amount
end

# good
account.withdraw(amount) # raises InsufficientFunds
```

Delegate deliberately (`delegate`/Forwardable) when the middle object genuinely
represents that concept; don't expose everything.

## Objects vs. data structures

- **Objects** hide data and expose behavior.
- **Data structures** expose data and have no behavior.
- Do not mix: an object that exposes getters and setters and has behavior is the
  worst of both worlds (the "hybrid").

Use `Data.define`/`Struct` for pure data; use classes for behavior.

## Data clumps and primitive obsession

```ruby
# data clump — the same three values travel together
def schedule(from, to, timezone)

# good
TimeRange = Data.define(:from, :to, :timezone)
def schedule(range)
```

```ruby
# primitive obsession
def charge(amount, currency)
  amount * RATES[currency]
end

# good — value object owns validation and formatting
class Money
  def initialize(amount, currency)
    @amount = amount
    @currency = currency
  end

  def convert_to(currency)
    self.class.new(@amount * RATES.fetch(currency), currency)
  end
end
```

## Magic numbers and strings

Name domain values so the code explains itself:

```ruby
# bad
sleep(86_400)
raise "too many" if attempts > 3
if user.role == "admin"

# good
SECONDS_PER_DAY = 86_400
MAX_LOGIN_ATTEMPTS = 3
ROLE_ADMIN = "admin"

sleep(SECONDS_PER_DAY)
raise TooManyAttempts if attempts > MAX_LOGIN_ATTEMPTS
if user.role == ROLE_ADMIN
```

Rules:

- Put constants where they belong: `Invoice::TAX_RATE`, not a global blob.
- Give the value meaning, not just a name: `MAX_RETRIES` is useful; `THREE = 3`
  is not.
- Prefer symbols/enums/a predicate method for status checks:
  `invoice.paid?` over `invoice.status == 2`.
- Use Ruby's numeric separators (`1_000_000`) for readability.
- A literal used once, locally, may be clearer inline; extract when it gains
  domain meaning or is repeated.
- Date/time literals belong in constants or configuration, never in logic.

## DRY, KISS and YAGNI

- **DRY:** every piece of knowledge has one authoritative representation. Apply
  the **rule of three** — tolerate two copies, extract on the third.
- Beware the **wrong abstraction**: if a shared helper needs flags and special
  cases, duplication may be cheaper. "Duplication is far cheaper than the wrong
  abstraction."
- **KISS:** prefer the simplest design that passes the tests.
- **YAGNI:** don't build extension points, factories or configuration for
  requirements that don't exist (speculative generality).

## Composition and inheritance

- Inherit only for a true "is-a" relationship with shared behavior.
- Prefer composition: inject and delegate to collaborators.
- Deep hierarchies (3+ levels) are hard to follow; flatten with modules or
  composition.
- Use modules for shared behavior when the relationship is "acts like".

## Service objects

When an operation doesn't fit any single domain object, use a small object with
one public method (`call`), explicit dependencies and a clear result:

```ruby
class PublishArticle
  def initialize(article:, notifier: Notifier.new)
    @article = article
    @notifier = notifier
  end

  def call
    @article.publish!
    @notifier.published(@article)
  end
end
```

Keep service objects thin: orchestration belongs there; business rules belong in
domain objects.
