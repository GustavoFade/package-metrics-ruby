# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Metrics::Abstractness do
  describe ".call" do
    it "returns 0.0 for a package with no abstract types" do
      expect(described_class.call(type_count: 2, abstract_type_count: 0)).to eq(0.0)
    end

    it "returns 1.0 when every type is abstract" do
      expect(described_class.call(type_count: 3, abstract_type_count: 3)).to eq(1.0)
    end

    it "returns the ratio rounded to four places" do
      expect(described_class.call(type_count: 2, abstract_type_count: 1)).to eq(0.5)
      expect(described_class.call(type_count: 3, abstract_type_count: 1)).to eq(0.3333)
      expect(described_class.call(type_count: 3, abstract_type_count: 2)).to eq(0.6667)
    end

    it "rejects an empty type count" do
      expect { described_class.call(type_count: 0, abstract_type_count: 0) }
        .to raise_error(ArgumentError)
    end
  end
end
