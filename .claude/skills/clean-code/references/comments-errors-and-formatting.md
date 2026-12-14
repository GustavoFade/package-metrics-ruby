# Comments, Formatting and Error Handling

Reference for the `clean-code` skill, based on *Clean Code* chapters 4–7.

## Contents

- [Comments](#comments)
- [Good comments](#good-comments)
- [Bad comments](#bad-comments)
- [Formatting](#formatting)
- [Error handling](#error-handling)
- [Boundaries](#boundaries)

## Comments

"Comments are always failures" — they compensate for our inability to express
intent in code. Prefer renaming and extracting over explaining.

```ruby
# bad — the comment restates the code
# increment the counter
counter += 1

# good — no comment needed
publish_attempts += 1
```

## Good comments

Comments are justified when they add information the code cannot carry:

- **Legal/license headers** where required.
- **Why, not what** — a non-obvious constraint, trade-off or bug workaround:

```ruby
# The upstream API returns 500 for rate limits; retrying is safe for GETs.
retry_get(request)
```

- **Warnings of consequences** other programmers must know:

```ruby
# Must run before the cache is warmed, or stale totals are served.
reset_totals_cache
```

- **TODO/FIXME with an owner or ticket** — never unbounded:

```ruby
# TODO(PF-123): remove once the legacy endpoint is retired.
```

- **Amplification** — explaining why apparently redundant code exists.
- **Public API documentation** (YARD) for gems and libraries.

## Bad comments

| Bad comment | Fix |
| --- | --- |
| Redundant ("creates a user") | Delete; rename the method |
| Misleading or outdated | Fix or delete; stale comments are worse than none |
| Journal/changelog in code | Delete; use git history |
| Commented-out code | Delete; version control remembers |
| Noise (`# default` on every attribute) | Delete |
| Position markers (`# ===== Section =====`) | Use classes/methods instead |
| Closing-brace comments (`end # if`) | Shorten the block |
| Attribution (`# added by X`) | Use `git blame` |
| Commented-out tests | Delete or restore |
| HTML/formatting clutter in comments | Keep plain text |

## Formatting

Formatting communicates structure. Agree on one style per team and automate it
(RuboCop, Standard).

### Vertical rules

- **Openness:** separate concepts with blank lines; no blank line immediately
  after a class/method declaration.
- **Density:** related lines stay close; unrelated lines do not.
- **Distance:** declare variables near their use; instance variables at the top
  of the class; dependent functions close together; callers above callees.
- **Order:** public API first, then private helpers, in the order they are used
  (the "newspaper" metaphor).

```ruby
class InvoiceRenderer
  def initialize(invoice)
    @invoice = invoice
  end

  def call
    "#{customer_name}: #{formatted_total}"
  end

  private

  def customer_name = @invoice.customer.name
  def formatted_total = format(TOTAL_FORMAT, @invoice.total)
end
```

### Horizontal rules

- Keep lines short enough to read without horizontal scrolling (commonly
  100–120 characters; follow the project's RuboCop config).
- Use spaces around operators and after commas.
- Do not horizontally align assignments across long distances — it hides
  differences.
- Prefer one statement per line; avoid semicolons.
- Indent consistently (two spaces in Ruby).

### Team rules

A style guide is more important than any particular rule being "right". Automate
it so reviews discuss design, not whitespace.

## Error handling

Error handling is part of the design, not an afterthought.

### Exceptions over return codes

```ruby
# bad — caller must remember to check
def parse(json)
  JSON.parse(json)
rescue JSON::ParserError
  nil
end

result = parse(payload)
return if result.nil?

# good — fail loudly with context
def parse!(json)
  JSON.parse(json)
rescue JSON::ParserError => error
  raise InvalidPayload, "could not parse payload: #{error.message}"
end
```

### Write the error path first

Start with `begin/rescue` (or the failing case) so the happy path does not
silently swallow problems. Extract rescue bodies into methods when they grow.

### Use specific exceptions and retain context

- Rescue `StandardError` subclasses, not `Exception`.
- Do not rescue broadly and continue silently.
- Wrap third-party errors in a domain error with the original cause
  (`raise DomainError, "..."` from `error`).
- Define an exception hierarchy by *what the caller can do*, not by internal
  layers.

```ruby
module PackageMetrics
  class Error < StandardError; end
  class ParseError < Error; end
  class InvalidConfiguration < Error; end
end
```

### Don't return nil

Returning `nil` forces every caller to guess whether it means "not found",
"not applicable" or "failed".

```ruby
# bad
def find_user(id)
  users[id]
end

# good — explicit outcome
def find_user!(id)
  users.fetch(id) { raise UserNotFound, "user #{id} not found" }
end

# or, if absence is normal, name it
def user_or_nil(id) = users[id]
```

Prefer `fetch`, an explicit `Result` object, or the null object pattern. Do not
pass `nil` as an argument to signal a default; make the default explicit.

### Fail fast

Validate preconditions at the boundary. A method should not accept an invalid
state and fail three calls later.

```ruby
def initialize(path)
  raise ArgumentError, "path is required" if path.nil? || path.empty?

  @path = path
end
```

## Boundaries

Third-party APIs leak their assumptions into your code. Contain them:

- Wrap external APIs in an adapter with your domain's vocabulary.
- Write **learning tests** against the third-party API to pin its behavior.
- Don't let vendor types cross the boundary into domain objects.
- Isolate version-specific quirks in one place so upgrades are local.
