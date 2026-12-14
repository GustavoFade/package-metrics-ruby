# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Metrics::Instability do
  describe ".call" do
    it "returns 0.0 when there are no couplings" do
      expect(described_class.call(afferent_coupling: 0, efferent_coupling: 0)).to eq(0.0)
    end

    it "returns 0.0 for a package only depended on" do
      expect(described_class.call(afferent_coupling: 3, efferent_coupling: 0)).to eq(0.0)
    end

    it "returns 1.0 for a package that only depends" do
      expect(described_class.call(afferent_coupling: 0, efferent_coupling: 2)).to eq(1.0)
    end

    it "returns the ratio rounded to four places" do
      expect(described_class.call(afferent_coupling: 1, efferent_coupling: 1)).to eq(0.5)
      expect(described_class.call(afferent_coupling: 2, efferent_coupling: 1)).to eq(0.3333)
    end
  end
end
