# Scaffolding and Code Layout

Reference for the official RubyGems guide: <https://guides.rubygems.org/make-your-own-gem/>

## Contents

- [Choosing and validating the name](#choosing-and-validating-the-name)
- [Scaffold with Bundler](#scaffold-with-bundler)
- [Minimal manual scaffold](#minimal-manual-scaffold)
- [Code layout and requires](#code-layout-and-requires)
- [Executables (CLI)](#executables-cli)

## Choosing and validating the name

- The gem name must be unique on RubyGems.org. Check before publishing:

```bash
gem search -r '^package-metrics$'
```

- **Hyphens vs. underscores:** a gem named `package-metrics` is required as
  `package_metrics` (Bundler generates `lib/package_metrics.rb`). Keep this
  mapping consistent in the gemspec, `require` calls and module names.
- Avoid names that collide with popular gems; namespace collisions are a strong
  reason to rename.

## Scaffold with Bundler

Recommended starting point:

```bash
bundle gem package-metrics --test=rspec --linter=rubocop --mit
```

Useful flags: `--test=rspec|minitest`, `--linter=rubocop|standard`,
`--ci=github|gitlab`, `--mit` / `--no-mit`.

Generated structure:

```
.
├── Gemfile              # dev dependencies; contains `gemspec`
├── Rakefile             # Bundler build/install/release tasks
├── package-metrics.gemspec
├── lib/
│   ├── package_metrics.rb        # main entry point
│   └── package_metrics/version.rb
├── spec/
│   ├── spec_helper.rb
│   └── package_metrics_spec.rb
├── .gitignore           # ignores pkg/, *.gem, .bundle/
└── LICENSE.txt (or LICENSE)
```

The command also asks about adding `CODE_OF_CONDUCT.md` and a license.

## Minimal manual scaffold

Only for understanding or quick experiments — prefer `bundle gem`.

```
.
├── hola.gemspec
└── lib
    └── hola.rb
```

```ruby
# lib/hola.rb
class Hola
  def self.hi
    puts "Hello world!"
  end
end
```

```ruby
# hola.gemspec
Gem::Specification.new do |s|
  s.name        = "hola"
  s.version     = "0.0.0"
  s.summary     = "Hola!"
  s.description = "A simple hello world gem"
  s.authors     = ["Your Name"]
  s.email       = "you@example.com"
  s.files       = ["lib/hola.rb"]
  s.homepage    = "https://rubygems.org/gems/hola"
  s.license     = "MIT"
end
```

Build, install and smoke-test manually:

```bash
gem build hola.gemspec
gem install ./hola-0.0.0.gem
```

```ruby
irb
> require "hola"
> Hola.hi
```

## Code layout and requires

Split code into files under `lib/<gem_name>/` and wire them from the entry point:

```
lib/
├── package_metrics.rb            # requires the public API
└── package_metrics/
    ├── version.rb
    ├── cli.rb
    ├── parser/
    ├── graph/
    ├── metrics/
    └── report/
```

```ruby
# lib/package_metrics.rb
require_relative "package_metrics/version"

module PackageMetrics
  class Error < StandardError; end
end

require_relative "package_metrics/cli"
```

- Use `require_relative` for internal files; plain `require` for gems.
- Namespace every constant under the gem module (`PackageMetrics::...`).
- Add every new runtime file to `spec.files` — or derive it from git (see
  [gemspec-and-dependencies.md](gemspec-and-dependencies.md)).
- Run code without installing by adding `lib` to the load path:

```bash
ruby -Ilib -rpackage_metrics -e 'p PackageMetrics::VERSION'
irb -Ilib -rpackage_metrics
```

## Executables (CLI)

1. Create `bin/<gem-name>` and make it executable:

```bash
mkdir -p bin
touch bin/package-metrics
chmod +x bin/package-metrics
```

```ruby
#!/usr/bin/env ruby
# frozen_string_literal: true

require "package_metrics"

PackageMetrics::CLI.start(ARGV)
```

2. Register it in the gemspec (the Bundler template already does this):

```ruby
spec.executables << "package-metrics"
# or: spec.executables = ["package-metrics"]
```

3. Test from source without installing:

```bash
ruby -Ilib ./bin/package-metrics --help
```

If the executable doesn't appear after `gem install`, the registration or the
executable bit is missing — see the pitfalls table in `SKILL.md`.
