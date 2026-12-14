# frozen_string_literal: true

require "spec_helper"
require "json"

RSpec.describe PackageMetrics::Report::Payload do
  subject(:payload) { described_class.call(result) }

  let(:result) do
    PackageMetrics::Report::AnalysisResult.new(
      metadata: metadata,
      packages: packages,
      skipped_files: skipped_files
    )
  end

  let(:metadata) do
    PackageMetrics::Report::Metadata.new(
      paths: ["lib"], grouping: :namespace, excludes: ["**/spec/**"],
      thresholds: { distance: 0.7, afferent: 20, efferent: nil },
      fail_above_distance: 0.7
    )
  end

  let(:packages) do
    [
      build(:package, name: "Billing", type_count: 2, abstract_type_count: 1,
                      afferent_coupling: 1, efferent_coupling: 1,
                      dependencies: ["Core"], dependents: ["Web"]),
      build(:package, name: "Core", type_count: 1, abstract_type_count: 0,
                      afferent_coupling: 2, efferent_coupling: 0,
                      dependencies: [], dependents: %w[Billing Web])
    ]
  end

  let(:skipped_files) do
    [PackageMetrics::Report::SkippedFile.new(
      path: "lib/broken.rb", reason: :syntax_error, message: "unexpected token"
    )]
  end

  it "returns the documented schema-1.0 keys" do
    expect(payload.keys).to eq(
      %w[schema_version tool_version analysis overview packages ranking skipped_files
         threshold_statuses]
    )
  end

  it "matches the JSON export exactly" do
    exported = JSON.parse(PackageMetrics::Report::JsonExporter.call(result))

    expect(payload).to eq(exported)
  end

  it "reads every value from the analysis result" do
    expect(payload["schema_version"]).to eq(result.schema_version)
    expect(payload["tool_version"]).to eq(result.tool_version)
    expect(payload["overview"]["package_count"]).to eq(2)
    expect(payload["packages"].map { |package| package["name"] }).to eq(%w[Billing Core])
    expect(payload["ranking"]).to eq(%w[Core Billing])
  end

  it "does not expose a mutable shared object" do
    expect(payload["analysis"]).not_to be(result.metadata)
  end
end
