# YARD Generation and Workflow

Reference for the `yard-documentation` skill.
Sources: <https://yardoc.org/>,
<https://rubydoc.info/gems/yard/file/docs/GettingStarted.md>

## Contents

- [Installation](#installation)
- [Generating documentation](#generating-documentation)
- [`.yardopts`](#yardopts)
- [Finding undocumented API](#finding-undocumented-api)
- [Preview server](#preview-server)
- [CI and quality gates](#ci-and-quality-gates)
- [Review workflow](#review-workflow)
- [Best practices](#best-practices)
- [When not to use YARD](#when-not-to-use-yard)

## Installation

Add YARD as a development dependency:

```ruby
# Gemfile
group :development do
  gem "yard", "~> 0.9", require: false
end
```

```sh
bundle install
```

This project's `.gitignore` already ignores `/doc/`, the default output
directory.

## Generating documentation

```sh
bundle exec yard doc                # generate the documentation
bundle exec yard doc --no-output    # parse and report problems without writing
bundle exec yard ri                 # generate RI data
bundle exec yard server --reload    # preview with auto-reload
bundle exec yard stats              # documentation coverage summary
bundle exec yard graph              # dependency graph of documented objects
```

`yardoc` is an alias for `yard doc`; `yri` is an alias for `yard ri`.

Pass files and extra documents explicitly when not using `.yardopts`:

```sh
bundle exec yard doc lib/**/*.rb - README.md LICENSE
```

The `-` separator marks extra files that are not Ruby source.

## `.yardopts`

Put recurring options in `.yardopts` at the project root:

```text
--markup markdown
--readme README.md
--output-dir doc
--no-private
--protected
lib/**/*.rb
-
README.md
LICENSE
```

- `--no-private` hides objects marked `@private`.
- `--protected` includes protected methods.
- `--markup markdown` renders Markdown in docstrings.
- `--readme` sets the landing page.
- `--output-dir` defaults to `doc/`.
- Extra non-Ruby documents go after the `-` line.

Then simply run `bundle exec yard doc`.

Useful one-off options:

```sh
bundle exec yard doc --plugin plugin-name
bundle exec yard doc --tag complexity:"McCabe Complexity"
bundle exec yard doc --hide-tag complexity
```

## Finding undocumented API

```sh
bundle exec yard stats --list-undoc
```

Review the list and document public objects first. `yard stats` reports
documentation coverage; treat uncovered public API as a gap, not uncovered
private helpers.

## Preview server

```sh
bundle exec yard server --reload
```

The server watches the codebase and reloads on page refresh. Use it while
writing docstrings to check formatting, cross-references, and examples.

## CI and quality gates

- Run `bundle exec yard doc` (or `yard stats`) in CI so parse errors and broken
  tags fail the build.
- Keep generation deterministic; do not commit `doc/`.
- If the project publishes docs, generate them from the released tag.
- A signature change is incomplete until its docstring and examples are updated.

## Review workflow

```
YARD Review Progress:
- [ ] Public class/module has a summary and, when useful, an @example
- [ ] Every public parameter has @param with a type and intent
- [ ] Keyword arguments documented with @param
- [ ] Options hashes documented with @option, including defaults
- [ ] Every meaningful return covered by @return (nil included)
- [ ] Every caller-visible exception has @raise
- [ ] Blocks documented with @yield/@yieldparam/@yieldreturn
- [ ] Internal API marked @api private or @private
- [ ] Deprecations have @deprecated with a migration path
- [ ] New public API has @since
- [ ] Cross-references use @see #method (no braces)
- [ ] Text is in English and free of typos
- [ ] `yard stats --list-undoc` reviewed for public gaps
- [ ] `yard doc` builds without warnings
```

## Best practices

- **Document the why and the contract.** The implementation shows the how.
- **Prioritize public API.** Private helpers need docs only when surprising.
- **Be precise about nil and booleans.** `[Boolean]`, `[String, nil]`.
- **Document failure modes.** Callers cannot guess which exceptions escape.
- **Document side effects and mutation.** `@note This mutates the cache.`
- **Document concurrency** when a method is not thread-safe.
- **Use `@deprecated` with a concrete replacement.**
- **Use `@since` for every new public method/class.**
- **Use `@api private` for public-in-Ruby internals.**
- **Keep documentation close to the code**; stale docs are worse than none.
- **Prefer one concise summary line**, then paragraphs, then tags.
- **Use `#-` at the end of file headers** to avoid attaching them to the first
  class.
- **Do not use YARD tags as inline TODO tracking**; use `@todo` or the issue
  tracker, not ad hoc comments.
- **Write in English** — project-wide language rule.

## When not to use YARD

- Specs and fixtures: test descriptions already document intent; YARD tags add
  noise.
- Trivial private helpers (`# @return [void]` adds nothing).
- Obvious getters/setters.
- Inline implementation rationale that is not part of the public contract — use
  a normal `#` comment and explain why.

A normal comment is the right tool for "why is this workaround here?"; a YARD
docstring is the right tool for "what may callers rely on?".
