# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Report::AnalysisResult do
  subject(:result) { described_class.new(metadata: metadata, packages: packages) }

  let(:metadata) do
    PackageMetrics::Report::Metadata.new(
      paths: ["lib"], grouping: :namespace, thresholds: { distance: 0.4 },
      fail_above_distance: 0.4
    )
  end

  let(:packages) do
    [
      build(:package, name: "Zeta", type_count: 1, abstract_type_count: 0,
                      afferent_coupling: 3, efferent_coupling: 0),
      build(:package, name: "Alpha", type_count: 2, abstract_type_count: 1,
                      afferent_coupling: 1, efferent_coupling: 1)
    ]
  end

  it "exposes the schema and tool versions" do
    expect(result.schema_version).to eq("1.0")
    expect(result.tool_version).to eq(PackageMetrics::VERSION)
  end

  it "sorts packages by name" do
    expect(result.packages.map(&:name)).to eq(%w[Alpha Zeta])
  end

  it "derives the ranking from the sorted packages" do
    expect(result.ranking).to eq(%w[Zeta Alpha])
  end

  it "derives the overview using the effective distance threshold" do
    expect(result.overview.packages_above_distance).to eq(1)
    expect(result.overview.average_distance).to eq(0.5)
  end

  it "builds one threshold status per package and metric" do
    statuses = result.threshold_statuses

    expect(statuses.length).to eq(6)
    expect(statuses.map(&:package_name).uniq).to eq(%w[Alpha Zeta])
    expect(statuses.select { |status| status.metric == :distance }
                   .map(&:status)).to contain_exactly(:ok, :exceeded)
  end

  it "declares the fail-above-distance gate" do
    expect(result.metadata.fail_above_distance).to eq(0.4)
  end

  it "is deterministic and immutable" do
    first = described_class.new(metadata: metadata, packages: packages)
    second = described_class.new(metadata: metadata, packages: packages)

    expect(first.packages).to eq(second.packages)
    expect(first.ranking).to eq(second.ranking)
    expect(first).to be_frozen
  end

  it "looks up packages by exact name" do
    expect(result.package("Alpha").name).to eq("Alpha")
    expect(result.package("Missing")).to be_nil
  end
end
