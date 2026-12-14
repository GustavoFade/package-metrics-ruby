# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Graph::Dependency do
  it "rejects self dependencies" do
    expect do
      described_class.new(source: "Billing", target: "Billing", origin: :constant)
    end.to raise_error(ArgumentError)
  end

  it "rejects unknown origins" do
    expect do
      described_class.new(source: "Billing", target: "Core", origin: :guess)
    end.to raise_error(ArgumentError, /origin/)
  end

  it "compares by source and target pair" do
    first = described_class.new(source: "A", target: "B", origin: :constant)
    second = described_class.new(source: "A", target: "B", origin: :load)
    reversed = described_class.new(source: "B", target: "A", origin: :constant)

    expect(first).to eq(second)
    expect(first.hash).to eq(second.hash)
    expect(first).not_to eq(reversed)
  end
end
