---
name: yard-documentation
description: Writes and reviews YARD documentation comments for Ruby code — docstring placement, @param/@return/@raise/@yield, type syntax, @example, @option, @overload, visibility directives, and yard doc/server/stats generation. Use when documenting or commenting Ruby code, adding YARD tags, generating API docs, or when the user mentions YARD, yardoc, docstrings, or API documentation.
---

# YARD Documentation

Based on the official YARD guides: <https://yardoc.org/>,
[Getting Started](https://rubydoc.info/gems/yard/file/docs/GettingStarted.md),
and [Tags](https://rubydoc.info/gems/yard/file/docs/Tags.md).

**Use YARD for code documentation.** When a class, module, method, or attribute
needs documenting, write the comment as a YARD docstring directly above it.
Plain comments remain appropriate for non-obvious implementation rationale.

## When to use this skill

- Documenting a public class, module, method, attribute, or constant;
- Adding or reviewing `@param`, `@return`, `@raise`, `@yield`, or `@example`;
- Choosing type syntax for parameters and return values;
- Marking internal, deprecated, or since-versioned API;
- Generating or checking documentation with `yard doc` / `yard stats`.

## Core rules

1. **Place the docstring directly above the object.** YARD binds the comment
   block to the next class/module/method/attribute.
2. **End file headers with `#-`** (no space) so they do not attach to the first
   class.
3. **Document public API first.** Private methods earn docstrings only when the
   contract is non-obvious.
4. **Document the contract, not the implementation.** Say what the caller may
   rely on and why; the code shows how.
5. **Every public parameter gets `@param`**, including keyword arguments.
6. **Every meaningful return gets `@return`**, including `nil` cases.
7. **Every exception the caller may see gets `@raise`.**
8. **Document blocks** with `@yield` / `@yieldparam` / `@yieldreturn`.
9. **Use `@option` for options hashes**, `@param` for keyword arguments.
10. **Types are conventions**: `[String]`, `[String, nil]`, `[Array<Package>]`,
    `[Hash{Symbol => String}]`, `[Boolean]`, `[void]`, `[self]`.
11. **Use `@example`** for non-obvious usage; `#=>` shows the result.
12. **Mark internals** with `@api private`; hide from output with `@private` or
    `@!visibility private` when needed.
13. **Write documentation in English** — project-wide language rule.
14. **Keep docs in sync** when signatures, return values, or errors change.

## Method template

```ruby
# Downloads a page and saves it to disk.
#
# The request is retried once on a timeout; the caller only sees the final
# outcome.
#
# @param url [String] the page URL (HTTP or HTTPS)
# @param directory [String] destination directory; created if missing
# @param timeout [Integer] seconds before the request aborts
# @param headers [Hash{Symbol => String}] extra request headers
# @return [Pathname] the saved file path
# @return [nil] when the response body is empty
# @raise [DownloadError] when the response is not successful
# @raise [ArgumentError] when +url+ is empty
# @example Save a page
#   download("https://example.com", directory: "pages", timeout: 10)
#   #=> #<Pathname:pages/example.com.html>
# @see #download_all
# @since 0.1.0
def download(url, directory:, timeout: 30, headers: {})
  # ...
end
```

## Class template

```ruby
# Resolves constant references to fully qualified names.
#
# A resolver snapshots the lexical nesting at the reference site and memoizes
# the outcome for the duration of one analysis. It never loads or executes the
# analyzed code.
#
# @example Resolve a relative reference
#   resolver.resolve("Bar", nesting: ["Foo"])
#   #=> "Foo::Bar"
#
# @since 0.1.0
class NamespaceResolver
  # @param registry [TypeRegistry] known types
  # @param nesting [Array<String>] lexical nesting, innermost first
  def initialize(registry, nesting)
    # ...
  end
end
```

## Workflow

```
YARD Progress:
- [ ] 1. Identify the public contract (params, return, errors, block)
- [ ] 2. Write the summary line: what it does, for whom
- [ ] 3. Add @param for every parameter, with types and intent
- [ ] 4. Add @return for every meaningful outcome, including nil
- [ ] 5. Add @raise for every caller-visible exception
- [ ] 6. Add @yield/@yieldparam/@yieldreturn when a block matters
- [ ] 7. Add @example when usage is not obvious
- [ ] 8. Mark internals with @api private or @private
- [ ] 9. Run `bundle exec yard stats --list-undoc` and review gaps
- [ ] 10. Build with `bundle exec yard doc`; fix warnings
```

## Common mistakes

| Mistake | Fix |
| --- | --- |
| `@param url String` | `@param url [String] the page URL` |
| `@return String` | `@return [String] the result` |
| Documenting options keys with `@param` | Use `@option options [String] :name ...` |
| `@see {#method}` | `@see #method` (no braces) |
| `@yield [String]` | `@yield [item]` uses parameter names; types go in `@yieldparam` |
| File header attached to the first class | End the header with `#-` |
| Tags on the wrong side of `attr_writer` | Put attribute docs on the reader/`attr_accessor` |
| `@private` expected to change Ruby visibility | It only affects documentation; use Ruby `private` too |
| Comment repeats the code | Explain intent, constraints, and failure modes |
| One `@raise` for several exceptions | One `@raise` per exception class |
| Docs updated but signature changed | Re-run `yard stats` and regenerate |

## Detailed references

Load only what the task needs:

- **Full tag catalog and syntax** → [references/tags-reference.md](references/tags-reference.md)
- **Type syntax, examples, overloads and options** → [references/types-and-examples.md](references/types-and-examples.md)
- **Generation, `.yardopts`, CI and review workflow** → [references/generation-and-workflow.md](references/generation-and-workflow.md)

## Project conventions

- All YARD text is in English.
- Document `lib/` public API; specs and fixtures do not need YARD tags.
- Domain objects (`Package`, `DependencyGraph`, `AnalysisResult`) document
  invariants in the class docstring.
- Calculators and parser rules document their contract, not the parsing steps.
- Use `@api private` for collaborators that are public in Ruby but internal to
  the gem's design.
- Generated docs go to `doc/`, which is gitignored.

## Verification

```sh
bundle exec yard stats --list-undoc   # find undocumented objects
bundle exec yard doc                  # build docs; fix warnings
bundle exec yard server --reload      # preview while writing
```

Documentation is part of the change: update it in the same commit/PR as the
signature or behavior it describes.
