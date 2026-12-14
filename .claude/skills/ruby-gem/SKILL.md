---
name: ruby-gem
description: Step-by-step guide to scaffold, structure, test, build, version and publish a Ruby gem (gemspec, lib layout, executables, dependencies, RSpec, gem build/install/push). Use when creating a new Ruby gem, packaging this project as a gem, or adding files, dependencies or executables to an existing gem.
---

# Creating a Ruby Gem

Based on the official guide: <https://guides.rubygems.org/make-your-own-gem/>

## When to use this skill

- Creating a new Ruby gem from scratch;
- Converting/structuring this project (`package-metrics`) for distribution as a gem;
- Adding files, runtime/development dependencies, or a CLI executable to a gem;
- Building, installing locally, versioning or publishing a gem.

## Core conventions at a glance

1. **Scaffold with `bundle gem`** — it generates a publishable gemspec, `lib/` layout, version file and metadata.
2. **Single version source** — `lib/<gem_name>/version.rb` feeds the gemspec.
3. **Name mapping** — a gem named `package-metrics` is required as `package_metrics` (`lib/package_metrics.rb`).
4. **Namespace everything** — define constants under the gem module (`PackageMetrics::...`), never at top level.
5. **Dependencies** — runtime in the gemspec (`add_dependency`), development in the `Gemfile`.
6. **`spec.files` must include every runtime file** — prefer `git ls-files`; a missing file breaks `require` for users.
7. **Register executables** — `spec.executables << "name"` plus `chmod +x bin/name`.
8. **Verify before publishing** — suite green, version bumped, changelog updated, built gem smoke-tested.
9. **Publishing is public and irreversible** — confirm with the user before `gem push` / `rake release`.

## Workflow

Copy this checklist when creating or packaging a gem:

```
Gem Progress:
- [ ] 1. Choose and validate the name (`gem search -r '^name$'`)
- [ ] 2. Scaffold: `bundle gem <name> --test=rspec --linter=rubocop --mit`
- [ ] 3. Implement code under `lib/<gem_name>/` and wire `lib/<gem_name>.rb`
- [ ] 4. Declare runtime deps in the gemspec; dev deps in the Gemfile
- [ ] 5. Add `bin/<gem-name>` and register it in `spec.executables` (if CLI)
- [ ] 6. Write specs (`bundle exec rspec`) and add the default Rake task
- [ ] 7. `rake build` + `rake install` and smoke-test from outside the repo
- [ ] 8. Bump `VERSION`, update `CHANGELOG.md` and `README.md`
- [ ] 9. Confirm with the user, then `gem signin` + `gem push` (or `rake release`)
- [ ] 10. Verify remote: `gem list -r <name>` and a clean `gem install`
```

## Common pitfalls

| Symptom | Cause / fix |
| --- | --- |
| `cannot load such file -- <gem>/foo` after install | File missing from `spec.files`; add it (or use `git ls-files`). |
| `require "package-metrics"` fails | Use the underscore form: `require "package_metrics"`. |
| Other gems pick up your constant | Don't define top-level constants; namespace under the gem module. |
| Development deps installed for users | Runtime deps in the gemspec, dev deps in the `Gemfile` only. |
| `rake release` aborts | Uncommitted changes, or the git tag doesn't match `VERSION`. |
| Executable not installed | Forgot `spec.executables << "name"` or `chmod +x bin/name`. |
| `Gem already taken` on push | Name unavailable on RubyGems.org; rename the gem. |
| HTTP 401/403 on push | Refresh credentials in `~/.gem/credentials` or complete OTP/MFA. |

## Detailed references

Load only what the task needs:

- **Naming, scaffolding, `lib/` layout and executables** → [references/scaffolding.md](references/scaffolding.md)
- **Gemspec fields, `files`, MFA metadata and dependencies** → [references/gemspec-and-dependencies.md](references/gemspec-and-dependencies.md)
- **RSpec setup and this project's fixtures/factories conventions** → [references/testing.md](references/testing.md)
- **Build, install, versioning, changelog, publishing and pre-release checklist** → [references/build-and-publish.md](references/build-and-publish.md)

## Publish safety

`gem push` and `rake release` are public, outward-facing and hard to reverse. Never run them without explicit user confirmation. `gem build`, `gem install ./file.gem` and local smoke tests are safe.
