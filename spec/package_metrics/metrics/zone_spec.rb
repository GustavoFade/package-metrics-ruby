# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Metrics::Zone do
  def zone(abstractness:, instability:, distance:)
    described_class.call(abstractness: abstractness, instability: instability, distance: distance)
  end

  it "classifies the zone of pain" do
    expect(zone(abstractness: 0.1, instability: 0.2, distance: 0.7)).to eq(:pain)
    expect(zone(abstractness: 0.0, instability: 0.0, distance: 1.0)).to eq(:pain)
  end

  it "classifies the zone of uselessness" do
    expect(zone(abstractness: 0.9, instability: 0.9, distance: 0.8)).to eq(:uselessness)
    expect(zone(abstractness: 0.8, instability: 0.9, distance: 0.7)).to eq(:uselessness)
  end

  it "classifies adequate packages inside the threshold" do
    expect(zone(abstractness: 0.1, instability: 0.2, distance: 0.6999)).to eq(:adequate)
    expect(zone(abstractness: 0.5, instability: 0.5, distance: 0.0)).to eq(:adequate)
  end

  it "classifies packages on the midpoint boundary by the documented quadrants" do
    expect(zone(abstractness: 0.5, instability: 0.1, distance: 0.4)).to eq(:adequate)
    expect(zone(abstractness: 0.4, instability: 0.5, distance: 0.1)).to eq(:adequate)
  end

  it "exposes the domain thresholds" do
    expect(described_class::ZONE_DISTANCE_THRESHOLD).to eq(0.7)
    expect(described_class::ZONE_MIDPOINT).to eq(0.5)
  end
end
