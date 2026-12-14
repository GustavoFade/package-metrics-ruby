# frozen_string_literal: true

# Helpers for resolving paths inside spec/fixtures.
module FixturePaths
  def fixtures_root
    Pathname.new(File.expand_path("../fixtures", __dir__))
  end

  def fixture_path(*parts)
    fixtures_root.join(*parts)
  end

  def project_fixture(name)
    fixture_path("projects", name)
  end
end

RSpec.configure do |config|
  config.include FixturePaths
end
