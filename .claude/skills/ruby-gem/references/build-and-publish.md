# Build, Versioning and Publishing

Reference for the official RubyGems guide: <https://guides.rubygems.org/make-your-own-gem/> and
<https://guides.rubygems.org/publishing/>

## Contents

- [Build, install and smoke-test](#build-install-and-smoke-test)
- [Versioning and changelog](#versioning-and-changelog)
- [Publish to RubyGems.org](#publish-to-rubygemsorg)
- [Post-publish checks](#post-publish-checks)
- [Troubleshooting](#troubleshooting)
- [Pre-publish checklist](#pre-publish-checklist)

## Build, install and smoke-test

```bash
rake build            # => pkg/package-metrics-0.1.0.gem
rake install          # builds and installs into the current Ruby
# or manually:
gem build package-metrics.gemspec
gem install ./package-metrics-0.1.0.gem
```

Smoke-test the installed gem **outside** the repository so the local `lib/` can't
mask a packaging problem:

```bash
cd /tmp && irb -rpackage_metrics
```

```ruby
PackageMetrics::VERSION
```

Inspect the package metadata and contents with `gem specification`,
`gem contents` and `tar -tf` (see
[gemspec-and-dependencies.md](gemspec-and-dependencies.md#verifying-packaged-contents)).

## Versioning and changelog

- Bump `lib/<gem_name>/version.rb` before every release — it feeds the gemspec.
- Follow [SemVer](https://semver.org/): breaking → major, features → minor,
  fixes → patch.
- Keep a `CHANGELOG.md` (e.g. [Keep a Changelog](https://keepachangelog.com/))
  and update it before pushing.
- Optional automation: `gem install gem-release`, then
  `gem bump --version minor` (or `major`, or an explicit `1.1.1`).

## Publish to RubyGems.org

**Confirm with the user first** — publishing is public and irreversible.

```bash
gem signin                  # email + password, API-key scopes, OTP if MFA
gem push pkg/package-metrics-0.1.0.gem
```

Expected output:

```
Pushing gem to https://rubygems.org...
Successfully registered gem: package-metrics (0.1.0)
```

With Bundler's `Rakefile`, a single command builds, tags and uploads:

```bash
rake release
```

`rake release` builds into `pkg/`, creates the git tag `vX.Y.Z`, pushes the tag
and uploads the gem — so the working tree must be clean and the tag must match
`VERSION`.

## Post-publish checks

```bash
gem list -r package-metrics
gem install package-metrics
```

Then run the smoke test again from a clean directory to confirm the published
gem works.

## Troubleshooting

| Error | Cause / fix |
| --- | --- |
| `Repushing of gem versions is not allowed` | That version already exists; bump `VERSION` and rebuild. |
| `Gem already taken` | The name is unavailable; rename the gem. |
| HTTP 401 / 403 | Refresh credentials in `~/.gem/credentials`, complete OTP/MFA, or check API-key scopes. |
| `rake release` aborts | Dirty git tree, or tag/`VERSION` mismatch — commit everything, fix the tag. |
| Missing executable after install | `spec.executables` entry missing or `bin/` file not executable. |

## Pre-publish checklist

- [ ] `bundle exec rspec` green.
- [ ] `rubocop` clean (if configured).
- [ ] `VERSION` bumped and `CHANGELOG.md` updated.
- [ ] `spec.files` covers all runtime files; no `spec/`, `pkg/`, tests or credentials.
- [ ] `required_ruby_version`, `license` and metadata complete.
- [ ] `README.md` documents install, usage and the public API.
- [ ] Built gem smoke-tested via `gem install` in a clean directory.
- [ ] Git tag matches `VERSION`; working tree clean before `rake release`.
- [ ] User has explicitly approved publishing.
