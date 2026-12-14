# frozen_string_literal: true

require "spec_helper"

RSpec.describe "PackageMetrics public API" do
  let(:clean_layers_root) { project_fixture("clean_layers") }

  it "accepts a String path" do
    result = PackageMetrics.analyze("lib", root: clean_layers_root)

    expect(result.package("CleanLayers::Domain")).not_to be_nil
  end

  it "accepts an Array of paths and Pathnames" do
    result = PackageMetrics.analyze(
      [Pathname.new("lib"), Pathname.new("lib/clean_layers")],
      root: clean_layers_root
    )

    expect(result.overview.package_count).to eq(4)
  end

  it "defaults root to the working directory" do
    result = Dir.chdir(clean_layers_root) { PackageMetrics.analyze("lib") }

    expect(result.metadata.paths).to eq(["lib"])
  end

  it "exposes Package readers" do
    package = PackageMetrics.analyze("lib", root: clean_layers_root).package("CleanLayers::Domain")

    expect(package).to have_attributes(
      name: "CleanLayers::Domain",
      type_count: 2,
      abstract_type_count: 1,
      afferent_coupling: 2,
      efferent_coupling: 0,
      abstractness: 0.5,
      instability: 0.0,
      distance: 0.5,
      zone: :adequate
    )
    expect(package.dependencies).to eq([])
    expect(package.dependents).to eq(
      %w[CleanLayers::Application CleanLayers::Infrastructure]
    )
  end

  it "returns nil for an unknown package" do
    result = PackageMetrics.analyze("lib", root: clean_layers_root)

    expect(result.package("Nope")).to be_nil
  end

  it "exposes the schema and tool versions" do
    result = PackageMetrics.analyze("lib", root: clean_layers_root)

    expect(result.schema_version).to eq("1.0")
    expect(result.tool_version).to eq(PackageMetrics::VERSION)
  end

  it "raises PathError for a missing path" do
    expect { PackageMetrics.analyze("missing", root: clean_layers_root) }
      .to raise_error(PackageMetrics::PathError)
  end

  it "accepts a programmatic config Hash" do
    result = PackageMetrics.analyze(
      "lib", root: clean_layers_root, config: { thresholds: { distance: 0.4 } }
    )

    expect(result.metadata.thresholds[:distance]).to eq(0.4)
    expect(result.overview.packages_above_distance).to eq(2)
  end

  it "accepts a Configuration object" do
    configuration = PackageMetrics::Configuration.from_hash(grouping: :file)
    result = PackageMetrics.analyze("lib", root: clean_layers_root, config: configuration)

    expect(result.metadata.grouping).to eq(:file)
  end

  it "raises ConfigurationError for an unknown config key" do
    expect do
      PackageMetrics.analyze("lib", root: clean_layers_root, config: { mystery: true })
    end.to raise_error(PackageMetrics::ConfigurationError, /unknown configuration key/)
  end

  it "keeps serialization out of the domain result" do
    result = PackageMetrics.analyze("lib", root: clean_layers_root)
    domain_methods = PackageMetrics::Report::AnalysisResult.instance_methods(false)

    expect(domain_methods).not_to include(:to_json, :to_csv)
    expect(result).not_to be_nil
  end

  it "keeps concurrent analyses independent" do
    results = Array.new(2) do
      Thread.new { PackageMetrics.analyze("lib", root: clean_layers_root) }
    end.map(&:value)

    expect(results.map(&:ranking).uniq.length).to eq(1)
    expect(results.map { |result| result.package("CleanLayers::Domain").name }.uniq.length).to eq(1)
  end
end
