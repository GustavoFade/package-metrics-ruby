# frozen_string_literal: true

require_relative "lib/package_metrics/version"

Gem::Specification.new do |spec|
  spec.name = "package-metrics"
  spec.version = PackageMetrics::VERSION
  spec.authors = ["PackageMetrics Contributors"]
  spec.summary = "Static architecture metrics for Ruby projects"
  spec.description = "Calculates afferent and efferent coupling, abstractness, " \
                     "instability, and distance from the main sequence for the " \
                     "packages of a Ruby project, without executing its code."
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.1"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir[
    "lib/**/*.rb",
    "lib/**/*.erb",
    "lib/**/*.css",
    "lib/**/*.js",
    "bin/*",
    "README.md",
    "AGENT.md",
    "package-metrics.gemspec"
  ]
  spec.bindir = "bin"
  spec.executables = ["package-metrics"]
  spec.require_paths = ["lib"]

  spec.add_dependency "csv", ">= 3.0"
  spec.add_dependency "mcp", "~> 1.13"
  spec.add_dependency "prism", "~> 1.0"
  spec.add_dependency "puma", ">= 6.0", "< 9"
  spec.add_dependency "rack", ">= 3.0"
end
