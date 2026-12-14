# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Report::Summary do
  subject(:summary) do
    described_class.call(
      PackageMetrics::Report::AnalysisResult.new(metadata: metadata, packages: packages)
    )
  end

  let(:metadata) do
    PackageMetrics::Report::Metadata.new(paths: ["lib"], grouping: :namespace)
  end

  let(:packages) do
    [
      build(:package, name: "Billing", type_count: 2, abstract_type_count: 1,
                      afferent_coupling: 1, efferent_coupling: 1),
      build(:package, name: "Core", type_count: 2, abstract_type_count: 1,
                      afferent_coupling: 2, efferent_coupling: 0),
      build(:package, name: "Customers", type_count: 1, abstract_type_count: 0,
                      afferent_coupling: 1, efferent_coupling: 1),
      build(:package, name: "Web", type_count: 1, abstract_type_count: 0,
                      afferent_coupling: 0, efferent_coupling: 2)
    ]
  end

  it "renders the exact English layout" do
    expected = <<~TEXT.chomp
      Analysis: lib  (grouping: namespace)

      Packages: 4   Average distance: 0.2500   Above threshold: 0   Skipped: 0

      Package                     Ca  Ce     A     I     D  Zone
      Billing                      1   1  0.50  0.50  0.00  adequate
      Core                         2   0  0.50  0.00  0.50  adequate
      Customers                    1   1  0.00  0.50  0.50  adequate
      Web                          0   2  0.00  1.00  0.00  adequate

      Top issues:
        1. Core                     D=0.5000  Ca=2  Ce=0
        2. Customers                D=0.5000  Ca=1  Ce=1
        3. Billing                  D=0.0000  Ca=1  Ce=1
        4. Web                      D=0.0000  Ca=0  Ce=2
    TEXT

    expect(summary).to eq(expected)
  end

  it "joins multiple paths in the header" do
    metadata = PackageMetrics::Report::Metadata.new(paths: %w[lib app], grouping: :file)
    result = PackageMetrics::Report::AnalysisResult.new(metadata: metadata, packages: [])

    expect(described_class.call(result)).to start_with("Analysis: lib, app  (grouping: file)")
  end

  it "states that there are no issues for an empty result" do
    result = PackageMetrics::Report::AnalysisResult.new(metadata: metadata, packages: [])

    expect(described_class.call(result)).to include("Top issues:\n  (none)")
  end

  it "lists at most five top issues" do
    many = (1..7).map do |index|
      build(:package, name: "P#{index}", type_count: 1, abstract_type_count: 0,
                      afferent_coupling: index, efferent_coupling: 0)
    end
    result = PackageMetrics::Report::AnalysisResult.new(metadata: metadata, packages: many)

    expect(described_class.call(result).scan(/^  \d+\. /).length).to eq(5)
  end
end
