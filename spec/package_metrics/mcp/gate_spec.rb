# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"

RSpec.describe PackageMetrics::Mcp::Gate do
  subject(:gate) { described_class.new(result: result, fail_above_distance: threshold) }

  let(:threshold) { nil }
  let(:result) do
    build(
      :analysis_result,
      packages: [
        build(:package, name: "Pain", type_count: 1, abstract_type_count: 0,
                        afferent_coupling: 3, efferent_coupling: 0),
        build(:package, name: "Useless", type_count: 1, abstract_type_count: 1,
                        afferent_coupling: 0, efferent_coupling: 1),
        build(:package, name: "Middle", type_count: 2, abstract_type_count: 1,
                        afferent_coupling: 0, efferent_coupling: 0)
      ]
    )
  end

  describe "when the gate is not configured" do
    it "reports no violation" do
      expect(gate).not_to be_configured
      expect(gate).not_to be_violated
      expect(gate.threshold).to be_nil
      expect(gate.packages_above_distance).to eq([])
    end
  end

  describe "when configured and passing" do
    let(:threshold) { 1.0 }

    it "reports the configured threshold without a violation" do
      expect(gate).to be_configured
      expect(gate.threshold).to eq(1.0)
      expect(gate).not_to be_violated
      expect(gate.packages_above_distance).to eq([])
    end
  end

  describe "when configured and violated" do
    let(:threshold) { 0.6 }

    it "lists the offending packages in ranking order" do
      expect(gate).to be_violated
      expect(gate.packages_above_distance).to eq(%w[Pain Useless])
    end
  end

  describe "#to_h" do
    let(:threshold) { 0.6 }

    it "returns the structured gate outcome" do
      expect(gate.to_h).to eq(
        "configured" => true,
        "threshold" => 0.6,
        "violated" => true,
        "packages_above_distance" => %w[Pain Useless]
      )
    end
  end
end
