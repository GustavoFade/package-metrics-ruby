# YARD Types, Examples and Overloads

Reference for the `yard-documentation` skill.
Source: <https://rubydoc.info/gems/yard/file/docs/Tags.md#Types>

## Contents

- [Type syntax](#type-syntax)
- [Common types in this project](#common-types-in-this-project)
- [Multiple return cases](#multiple-return-cases)
- [Options and defaults](#options-and-defaults)
- [Blocks](#blocks)
- [Writing examples](#writing-examples)
- [Overloads](#overloads)
- [Types are documentation](#types-are-documentation)

## Type syntax

Types are an optional bracketed list: `[String, Array<String>, nil]`. They are
**conventions**, not enforced by Ruby; YARD mostly passes them through.

| Form | Example | Meaning |
| --- | --- | --- |
| Simple class | `[String]`, `[MyClass]` | Instance of that class |
| Boolean | `[Boolean]` | Convention for `TrueClass` or `FalseClass` |
| Literal booleans | `[true, false]` | Explicit alternatives |
| No meaningful value | `[void]` | Side-effect method |
| Nil union | `[String, nil]` | Value or absence |
| Self | `[self]` | Returns the receiver (fluent API) |
| Symbol literal | `[:json]` | A specific symbol |
| String literal | `["json"]` | A specific string |
| Union | `[Integer \| String]` | Either type |
| Intersection | `[Foo & #bar]` | Satisfies both |
| Duck type | `[#to_s]` | Responds to the method |
| Parameterized | `[Array<Package>]` | Array of packages |
| Hash shape | `[Hash{Symbol => String}]` | Symbol keys, string values |
| Mixed hash keys | `[Hash{:name, :title => String}]` | Symbol or string keys |
| Ordered tuple | `[Array(String, Integer)]` | Exactly those types in order |
| Grouping | `[[Foo \| Bar] & Baz]` | Extra brackets override precedence inside the list |

Notes:

- An omitted parameterized name defaults to `Array` or `Hash`:
  `<String>` means `Array<String>`.
- `&` binds tighter than `|`.
- Separate hash key groups with `;`: `[Hash{:name => String; :age => Integer}]`.
- `nil`, `true`, `false`, `self`, `void`, symbols, and string literals are
  recognized literals.

## Common types in this project

```ruby
# @param paths [Array<String>] relative or absolute paths
# @param grouping [Symbol] :namespace, :file, or :class
# @param thresholds [Hash{Symbol => Numeric}] distance, afferent, efferent
# @return [Array<Package>] packages sorted by name
# @return [Float, nil] average distance, or nil without packages
# @return [Boolean] true when the threshold is exceeded
# @return [void]
# @return [self]
```

More examples:

```ruby
# @param dependencies [Array<String>] sorted package names
# @param zone [Symbol] one of :pain, :uselessness, :adequate
# @param metadata [Hash{Symbol => Object}] execution metadata
# @param renderer [#call] anything responding to call(result)
# @return [Hash{String => Package}] packages keyed by name
```

## Multiple return cases

Use one `@return` per distinct outcome; start each description with "if ...".

```ruby
# @return [Package] if the name is known
# @return [nil] if no package matches
def package(name)
end

# @return [Integer] the count when coupling is present
# @return [Float] 0.0 when Ca + Ce is zero
def instability
end
```

## Options and defaults

```ruby
# @param options [Hash] export options
# @option options [String] :format ('json') output format
# @option options [String, nil] :output (nil) destination file; nil writes to stdout
# @option options [Boolean] :pretty (false) indent the JSON
def export(**options)
end
```

- The default in parentheses is documentation only.
- Keyword parameters use `@param`, not `@option`:

```ruby
# @param timeout [Integer] seconds before aborting
# @param headers [Hash{Symbol => String}] extra request headers
def request(url, timeout: 30, headers: {})
end
```

## Blocks

`@yield` lists parameter **names**; use `@yieldparam` for types and
`@yieldreturn` for the block's required result.

```ruby
# Yields each package to the block.
#
# @yield [package] each package in the report
# @yieldparam package [Package] the current package
# @yieldreturn [Boolean] true to keep the package
# @return [Array<Package>] the kept packages
def select_packages
  @packages.select { |package| yield(package) }
end
```

## Writing examples

`@example` starts with an optional title; the indented block is code. Use
`#=>` to show results and make the example executable by a human.

```ruby
# @example Analyze the lib directory
#   report = PackageMetrics.analyze("lib")
#   report.packages.map(&:name)
#   #=> ["MyApp::Billing", "MyApp::Core"]
#
# @example With configuration
#   PackageMetrics.analyze("lib", config: { grouping: :file })
```

Guidelines:

- Show the most common call first.
- Use real domain names from the project.
- Keep examples short; do not reimplement the method.
- Update examples when the API changes.
- Use a code fence inside a docstring only if the project uses Markdown markup;
  indentation alone is sufficient for YARD examples.

## Overloads

Use `@overload` when one method accepts genuinely different call shapes.

```ruby
# @overload find(id)
#   Finds by numeric id.
#   @param id [Integer] the record id
#   @return [Record] the matching record
#
# @overload find(name)
#   Finds by name.
#   @param name [String] the record name
#   @return [Record] the matching record
#
# @raise [NotFound] when nothing matches
def find(key)
end
```

For attributes, document both sides with `@overload` on the reader/accessor:

```ruby
# @return [Numeric] the amplitude
# @overload amplitude=(value)
#   @param value [Numeric] the new amplitude
attr_accessor :amplitude
```

Documentation on a separate `attr_writer` is ignored.

## Types are documentation

- YARD types communicate the contract to readers and to documentation tooling;
  they do **not** enforce anything at runtime.
- If the project needs enforcement, use RBS, Sorbet, or runtime checks — and
  keep the YARD types consistent with them.
- Prefer precise domain types over `Object` or `Hash`.
- Never widen a type to make a failing example pass; fix the contract.
