# frozen_string_literal: true

require "spec_helper"
require "json"

RSpec.describe PackageMetrics::Report::JsonExporter do
  subject(:payload) do
    result = PackageMetrics::Report::AnalysisResult.new(
      metadata: metadata, packages: packages, skipped_files: skipped_files
    )
    JSON.parse(described_class.call(result))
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

  it "emits the schema and tool versions" do
    expect(payload["schema_version"]).to eq("1.0")
    expect(payload["tool_version"]).to eq(PackageMetrics::VERSION)
  end

  it "emits the effective analysis configuration" do
    expect(payload["analysis"]).to eq(
      "paths" => ["lib"],
      "grouping" => "namespace",
      "excludes" => ["**/spec/**"],
      "thresholds" => { "distance" => 0.7, "afferent" => 20, "efferent" => nil },
      "fail_above_distance" => 0.7
    )
  end

  it "emits the overview with zone counts" do
    expect(payload["overview"]).to eq(
      "package_count" => 2,
      "average_distance" => 0.5,
      "packages_above_distance" => 1,
      "skipped_file_count" => 1,
      "zone_counts" => { "pain" => 1, "uselessness" => 0, "adequate" => 1 }
    )
  end

  it "emits sorted packages with all metric fields" do
    billing = payload["packages"].first

    expect(payload["packages"].map { |package| package["name"] }).to eq(%w[Billing Core])
    expect(billing).to include(
      "name" => "Billing",
      "type_count" => 2,
      "abstract_type_count" => 1,
      "afferent_coupling" => 1,
      "efferent_coupling" => 1,
      "abstractness" => 0.5,
      "instability" => 0.5,
      "distance" => 0.0,
      "zone" => "adequate",
      "dependencies" => ["Core"],
      "dependents" => ["Web"]
    )
  end

  it "emits ranking as package names" do
    expect(payload["ranking"]).to eq(%w[Core Billing])
  end

  it "emits skipped files with a stable reason" do
    expect(payload["skipped_files"]).to eq(
      [{ "path" => "lib/broken.rb", "reason" => "syntax_error",
         "message" => "unexpected token" }]
    )
  end

  it "emits root threshold statuses distinct from the analysis thresholds" do
    expect(payload["threshold_statuses"].first).to eq(
      "package" => "Billing", "metric" => "distance",
      "limit" => 0.7, "value" => 0.0, "status" => "ok"
    )
    expect(payload["threshold_statuses"].length).to eq(6)
    expect(payload["analysis"]["thresholds"]).to be_a(Hash)
  end

  it "emits null thresholds when they are not configured" do
    result = PackageMetrics::Report::AnalysisResult.new(
      metadata: PackageMetrics::Report::Metadata.new(paths: ["lib"], grouping: :namespace),
      packages: []
    )

    thresholds = JSON.parse(described_class.call(result))["analysis"]["thresholds"]

    expect(thresholds).to eq("distance" => nil, "afferent" => nil, "efferent" => nil)
  end

  it "contains no timestamps or absolute paths" do
    result = PackageMetrics::Report::AnalysisResult.new(metadata: metadata, packages: packages)
    output = described_class.call(result)

    expect(output).not_to include("generated_at")
    expect(output).not_to match(%r{/home/|/tmp/})
  end

  it "is deterministic" do
    result = PackageMetrics::Report::AnalysisResult.new(metadata: metadata, packages: packages)
    first_output = described_class.call(result)
    second_output = described_class.call(result)

    expect(first_output).to eq(second_output)
  end
end
