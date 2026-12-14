# frozen_string_literal: true

require "spec_helper"

RSpec.describe "package-metrics.gemspec" do
  subject(:specification) { Gem::Specification.load(gemspec_path) }

  let(:gemspec_path) { File.expand_path("../../package-metrics.gemspec", __dir__) }
  let(:template_files) do
    %w[
      lib/package_metrics/report/templates/report.html.erb
      lib/package_metrics/report/templates/report.css
      lib/package_metrics/report/templates/report.js
    ]
  end

  it "packages the self-contained report template assets" do
    expect(specification.files).to include(*template_files)
  end
end
