# frozen_string_literal: true

if ENV["COVERAGE"] == "true"
  require "simplecov"

  SimpleCov.start do
    track_files "lib/**/*.rb"
    add_filter "/spec/"
    add_filter "/examples/"
    # Loaded by Bundler (gemspec) before SimpleCov starts.
    add_filter "/lib/package_metrics/version.rb"
    minimum_coverage 100
  end
end

require "package_metrics"
require "fileutils"
require "pathname"

require "factory_bot"

Dir[File.join(__dir__, "support", "**", "*.rb")].each { |file| require file }
Dir[File.join(__dir__, "factories", "**", "*.rb")].each { |file| require file }

RSpec.configure do |config|
  config.include FactoryBot::Syntax::Methods

  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.shared_context_metadata_behavior = :apply_to_host_groups
  config.disable_monkey_patching!
  config.order = :random
  Kernel.srand config.seed
end
