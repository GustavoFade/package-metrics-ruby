# YARD Tag Reference

Reference for the `yard-documentation` skill.
Source: <https://rubydoc.info/gems/yard/file/docs/Tags.md>

## Contents

- [Tag forms and placement](#tag-forms-and-placement)
- [Parameters and returns](#parameters-and-returns)
- [Errors](#errors)
- [Blocks](#blocks)
- [Options hashes](#options-hashes)
- [Examples](#examples)
- [Documentation tags](#documentation-tags)
- [Visibility and API tags](#visibility-and-api-tags)
- [Overloads and references](#overloads-and-references)
- [Directives](#directives)
- [Custom tags](#custom-tags)

## Tag forms and placement

- **Metadata tags** start with `@` and attach information to the object.
- **Directives** start with `@!` and may create objects or change parsing state.
- Tags start at the beginning of a comment line; indented continuation lines
  extend the tag:

```ruby
# @param url [String] the page URL
#   including its query string
```

- The first line cannot be split for `@example`, `@overload`, `@!macro`,
  `@!method`, or `@!attribute`.
- A docstring binds to the next code object. A file header needs `#-` on its own
  line to avoid attaching to the first class.
- Reference tags copy another object's tags: `@param (see #clean)`.

## Parameters and returns

### `@param name [Types] description`

Documents a regular or keyword parameter. Use it for every public argument.

```ruby
# @param url [String] the page URL
# @param directory [String] the destination directory
# @param timeout [Integer] seconds before aborting
def download(url, directory:, timeout: 30)
end
```

### `@return [Types] description`

Documents the return value. Multiple `@return` tags describe distinct cases;
each case should start with "if ...".

```ruby
# @return [Package] the package with the given name
# @return [nil] if no package matches
def find(name)
end
```

### `@raise [Types] description`

Documents an exception the caller may see. Use one tag per exception class.

```ruby
# @raise [ConfigurationError] if paths are missing
# @raise [PathError] if a configured path does not exist
def analyze(paths)
end
```

## Blocks

### `@yield [parameters] description`

The bracket list contains parameter **names**, not types.

```ruby
# @yield [package] each package in the report
def each_package
  @packages.each { |package| yield(package) }
end
```

### `@yieldparam name [Types] description`

Documents a yielded parameter.

```ruby
# @yieldparam package [Package] the current package
```

### `@yieldreturn [Types] description`

Documents what the caller's block must return.

```ruby
# @yieldreturn [Boolean] true to keep the package
def filter
end
```

## Options hashes

### `@option name [Types] option_key (default_value) description`

Documents an options hash. The default is optional and goes in parentheses.

```ruby
# @param opts [Hash] formatting options
# @option opts [String] :title ('Analysis') report title
# @option opts [Integer] :limit (50) maximum rows
# @option opts [Boolean] :color (true) enable ANSI colors
def render(opts = {})
end
```

For keyword parameters, use `@param`, not `@option`.

## Examples

### `@example Optional title` → indented code block

The first line is an optional title; the indented block is the example.

```ruby
# @example Reverse a string
#   "mystring".reverse #=> "gnirtsym"
def reverse
end
```

## Documentation tags

| Tag | Purpose | Example |
| --- | --- | --- |
| `@see name description` | Adds a "See Also" link; URLs and code objects link automatically | `@see #download_all` |
| `@note description` | Emphasized callout at the top of the docstring | `@note This mutates the cache.` |
| `@deprecated description` | Marks the object obsolete and recommends a migration | `@deprecated Use {#bar} instead.` |
| `@since description` | Version in which the object was added; transitive | `@since 0.1.0` |
| `@todo description` | TODO item, queryable with `yard list --query '@todo'` | `@todo Support autoload.` |
| `@abstract description` | Marks a class/module/method as abstract | `@abstract Subclass and override {#run}.` |
| `@author description` | Author information | `@author Ada <ada@example.com>` |
| `@version description` | Version at finer granularity than the library | `@version 2.0` |

Do **not** write `@see {#method}`; braces are incorrect. Use `@see #method`.

## Visibility and API tags

| Tag | Effect |
| --- | --- |
| `@api public` / `@api private` | Declares which API the object belongs to; transitive unless redefined. `@api private` produces a notice in output. |
| `@private` | Marks logical visibility as private; transitive. Use with `--no-private` to hide from output. |
| `@!visibility private` | Changes parsing visibility for the object (or following objects when standalone). |

`@private` affects **documentation**, not Ruby runtime visibility. Keep the Ruby
`private` keyword for actual encapsulation.

## Overloads and references

### `@overload method_signature(parameters)` → indented docstring

Describes an alternate call signature with its own tags.

```ruby
# @overload find(id)
#   @param id [Integer] the record id
#   @return [Record] the matching record
# @overload find(name)
#   @param name [String] the record name
#   @return [Record] the matching record
def find(key)
end
```

Place both overloads on the same method declaration.

### Reference tags

Copy another object's tags with `(see ...)`:

```ruby
# @param (see #clean)
# @return (see #clean)
def sanitize(input)
end
```

Additional text and tags must come after the reference.

## Directives

### `@!attribute [r|w|rw] name` → indented docstring

Defines a dynamically declared attribute when there is no explicit `attr_*`.
Default is read/write; flags are `[r]`, `[w]`, or `[rw]`.

```ruby
# @!attribute [r] count
#   @return [Integer] the number of items
```

### `@!method signature(parameters)` → indented docstring

Defines a method created through metaprogramming.

```ruby
# @!method quit(username, message = "Bye")
#   Sends a quit message.
#   @param username [String] the user to quit
#   @param message [String] the message
quit_message_method
```

### `@!scope class|instance`

Changes the parsing scope for one object or subsequent objects.

```ruby
# @!scope class
cattr_accessor :subclasses
```

### `@!parse [language] code`

Parses code as though it appeared in the source at that point.

```ruby
# @!parse include UserMixin
# @!parse extend UserMixin::ClassMethods
```

### `@!group description` / `@!endgroup`

Groups subsequent methods and attributes under a heading until `@!endgroup` or
a scope change.

```ruby
# @!group Callbacks
def before_filter; end
def after_filter; end
# @!endgroup
```

### `@!macro [attach|new] optional_name`

Defines or expands reusable docstring text. `$0` is the method name, `$1`, `$2`
are call arguments, `$&` is the full source line, and `${N-M}` is a range.

```ruby
# @!macro [new] returnself
#   @return [self] returns itself

# @macro returnself
def map; end
```

`[attach]` applies the macro implicitly to later matching DSL calls.

## Custom tags

Define project tags in `.yardopts` or on the command line:

```bash
yard doc --tag complexity:"McCabe Complexity"
yard doc --tag rest_url:"REST URL" --hide-tag complexity
```

Project-specific tags may be namespaced (`projectname.tagname`). Prefer standard
tags unless the project has a real need for a custom one.
