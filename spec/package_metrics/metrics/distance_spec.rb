# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Metrics::Distance do
  describe ".call" do
    it "returns zero on the main sequence" do
      expect(described_class.call(abstractness: 0.5, instability: 0.5)).to eq(0.0)
      expect(described_class.call(abstractness: 0.0, instability: 1.0)).to eq(0.0)
      expect(described_class.call(abstractness: 1.0, instability: 0.0)).to eq(0.0)
    end

    it "returns one at the maximum distance" do
      expect(described_class.call(abstractness: 0.0, instability: 0.0)).to eq(1.0)
      expect(described_class.call(abstractness: 1.0, instability: 1.0)).to eq(1.0)
    end

    it "returns the absolute distance rounded to four places" do
      expect(described_class.call(abstractness: 0.2, instability: 0.3)).to eq(0.5)
      expect(described_class.call(abstractness: 0.3333, instability: 0.6667)).to eq(0.0)
    end
  end
end
