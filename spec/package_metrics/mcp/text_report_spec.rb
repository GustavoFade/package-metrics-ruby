# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"

RSpec.describe PackageMetrics::Mcp::TextReport do
  subject(:text) { described_class.call(result, warnings: warnings, gate: gate) }

  let(:warnings) { [] }
  let(:gate) { PackageMetrics::Mcp::Gate.new(result: result, fail_above_distance: nil) }
  let(:result) do
    build(
      :analysis_result,
      packages: [
        build(:package, name: "Pain", type_count: 1, abstract_type_count: 0,
                        afferent_coupling: 3, efferent_coupling: 0),
        build(:package, name: "Stable", type_count: 2, abstract_type_count: 1,
                        afferent_coupling: 1, efferent_coupling: 1)
      ]
    )
  end

  describe ".call" do
    it "starts with the terminal summary" do
      expect(text).to start_with("Analysis: lib  (grouping: namespace)")
      expect(text).to include("Packages: 2")
      expect(text).to include("Pain")
    end

    it "omits the warnings and gate sections when they are absent" do
      expect(text).not_to include("Warnings:")
      expect(text).not_to include("Distance gate:")
    end

    it "lists configuration warnings in their original order" do
      warnings = ["unknown configuration key: mystery", "unknown report configuration key: extra"]

      expect(described_class.call(result, warnings: warnings, gate: gate))
        .to include("Warnings:\n- unknown configuration key: mystery\n" \
                    "- unknown report configuration key: extra")
    end

    it "reports a passed gateway" do
      gate = PackageMetrics::Mcp::Gate.new(result: result, fail_above_distance: 1.0)

      expect(described_class.call(result, warnings: [], gate: gate))
        .to include("Distance gate: passed at 1.0")
    end

    it "reports the failed gate with the offending package names" do
      gate = PackageMetrics::Mcp::Gate.new(result: result, fail_above_distance: 0.6)

      expect(described_class.call(result, warnings: [], gate: gate))
        .to include("Distance gate: FAILED at 0.6. Packages above distance: Pain")
    end

    it "is deterministic for the same input" do
      gate = PackageMetrics::Mcp::Gate.new(result: result, fail_above_distance: 0.6)

      first = described_class.call(result, warnings: ["w"], gate: gate)
      second = described_class.call(result, warnings: ["w"], gate: gate)

      expect(first).to eq(second)
    end
  end
end
