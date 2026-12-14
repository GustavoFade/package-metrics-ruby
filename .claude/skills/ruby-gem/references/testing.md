# Testing a Gem with RSpec

Reference for the official RubyGems guide: <https://guides.rubygems.org/make-your-own-gem/>, adapted to this project.

## Contents

- [RSpec setup](#rspec-setup)
- [Default Rake task](#default-rake-task)
- [This project's conventions](#this-projects-conventions)
- [FactoryBot configuration](#factorybot-configuration)
- [Running the suite](#running-the-suite)

## RSpec setup

Add RSpec as a development dependency (the `bundle gem --test=rspec` scaffold
does this):

```ruby
# Gemfile
group :development, :test do
  gem "rspec", "~> 3.13"
end
```

Or, manually, in the gemspec:

```ruby
spec.add_development_dependency "rspec", "~> 3.0"
```

Specs live in `spec/`:

```ruby
# spec/package_metrics_spec.rb
RSpec.describe PackageMetrics do
  it "has a version number" do
    expect(PackageMetrics::VERSION).not_to be_nil
  end
end
```

## Default Rake task

Wire the suite so plain `rake` runs it:

```ruby
# Rakefile
require "bundler/gem_tasks"
require "rspec/core/rake_task"

RSpec::Core::RakeTask.new(:spec)
task default: :spec
```

## This project's conventions

This gem uses two complementary resources (see the project README):

- **Fixtures** in `spec/fixtures/` — small Ruby projects used as **analyzer
  input**, not Rails test fixtures. Each fixture isolates a scenario (e.g.
  `clean_layers/`, `cyclic_dependencies/`, `god_package/`) and enables
  end-to-end assertions on the dependency graph and metrics.
- **FactoryBot factories** in `spec/factories/` — build domain objects
  (`:package`, `:class_metric`, `:dependency_graph`, `:analysis_report`) so
  specs don't depend on parser internals.

Use fixtures when testing the parser/end-to-end analysis; use factories when
testing calculators and report builders.

For RSpec style rules (structure, matchers, doubles, data), use the
`rspec-best-practices` skill instead of restating them here.

## FactoryBot configuration

```ruby
# spec/support/factory_bot.rb
RSpec.configure do |config|
  config.include FactoryBot::Syntax::Methods
  config.before(:suite) do
    FactoryBot.find_definitions
  end
end
```

Require support files from `spec/spec_helper.rb`:

```ruby
Dir[File.join(__dir__, "support", "**", "*.rb")].sort.each { |f| require f }
```

## Running the suite

```bash
bundle exec rspec            # full suite
bundle exec rake             # default task (same, via Rakefile)
bundle exec rspec spec/package_metrics/metrics/instability_spec.rb
```

The suite must be green before `rake build` and before publishing.
