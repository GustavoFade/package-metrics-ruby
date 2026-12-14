# frozen_string_literal: true

require "spec_helper"
require "csv"

RSpec.describe PackageMetrics::Report::CsvExporter do
  subject(:rows) do
    result = PackageMetrics::Report::AnalysisResult.new(metadata: metadata, packages: packages)
    CSV.parse(described_class.call(result)).drop(1)
  end

  let(:header) do
    "package,type_count,abstract_type_count,afferent_coupling,efferent_coupling," \
      "abstractness,instability,distance,zone,dependencies,dependents," \
      "distance_status,afferent_status,efferent_status"
  end

  let(:metadata) do
    PackageMetrics::Report::Metadata.new(
      paths: ["lib"], grouping: :namespace, thresholds: { distance: 0.4, afferent: nil }
    )
  end

  let(:packages) do
    [
      build(:package, name: "Billing", type_count: 2, abstract_type_count: 1,
                      afferent_coupling: 2, efferent_coupling: 1,
                      dependencies: %w[Core Web], dependents: ["Admin"]),
      build(:package, name: "Core", type_count: 1, abstract_type_count: 0,
                      afferent_coupling: 0, efferent_coupling: 2,
                      dependencies: %w[Billing Web], dependents: [])
    ]
  end

  it "emits the 14-column header" do
    expect(described_class.call(
      PackageMetrics::Report::AnalysisResult.new(metadata: metadata, packages: [])
    ).lines.first.strip).to eq(header)
  end

  it "emits one sorted row per package with four-decimal metrics" do
    expect(rows.map(&:first)).to eq(%w[Billing Core])
    billing = rows.find { |row| row.first == "Billing" }

    expect(billing[1..8]).to eq(%w[2 1 2 1 0.5000 0.3333 0.1667 adequate])
  end

  it "joins dependencies and dependents with semicolons" do
    billing = rows.find { |row| row.first == "Billing" }

    expect(billing[9]).to eq("Core;Web")
    expect(billing[10]).to eq("Admin")
  end

  it "emits the threshold statuses per metric" do
    billing = rows.find { |row| row.first == "Billing" }
    core = rows.find { |row| row.first == "Core" }

    expect(billing[11..13]).to eq(%w[ok not_configured not_configured])
    expect(core[11..13]).to eq(%w[ok not_configured not_configured])
  end

  it "marks crossed thresholds as exceeded" do
    low_threshold = PackageMetrics::Report::Metadata.new(
      paths: ["lib"], grouping: :namespace, thresholds: { distance: 0.1, efferent: 1 }
    )
    result = PackageMetrics::Report::AnalysisResult.new(metadata: low_threshold, packages: packages)
    parsed = CSV.parse(described_class.call(result)).drop(1)
    billing = parsed.find { |row| row.first == "Billing" }
    core = parsed.find { |row| row.first == "Core" }

    expect(billing[11]).to eq("exceeded")
    expect(core[13]).to eq("exceeded")
  end

  it "quotes names according to RFC 4180" do
    quoted = build(:package, name: 'Weird, "Quoted"', dependencies: ['Dep, "One"'])
    result = PackageMetrics::Report::AnalysisResult.new(metadata: metadata, packages: [quoted])
    output = described_class.call(result)

    parsed = CSV.parse(output)
    expect(parsed[1][0]).to eq('Weird, "Quoted"')
    expect(parsed[1][9]).to eq('Dep, "One"')
    expect(output).to include('"Weird, ""Quoted"""')
  end
end
