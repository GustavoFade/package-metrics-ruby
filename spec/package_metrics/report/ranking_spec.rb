# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Report::Ranking do
  it "orders by distance descending" do
    packages = [
      build(:package, name: "Near", type_count: 2, abstract_type_count: 1,
                      afferent_coupling: 1, efferent_coupling: 1),
      build(:package, name: "Far", type_count: 1, abstract_type_count: 0,
                      afferent_coupling: 3, efferent_coupling: 0)
    ]

    expect(described_class.call(packages)).to eq(%w[Far Near])
  end

  it "breaks ties by coupling descending, then name ascending" do
    packages = [
      build(:package, name: "Zeta", type_count: 1, abstract_type_count: 0,
                      afferent_coupling: 1, efferent_coupling: 1),
      build(:package, name: "Alpha", type_count: 1, abstract_type_count: 0,
                      afferent_coupling: 1, efferent_coupling: 1),
      build(:package, name: "Popular", type_count: 1, abstract_type_count: 0,
                      afferent_coupling: 4, efferent_coupling: 1)
    ]

    expect(described_class.call(packages)).to eq(%w[Popular Alpha Zeta])
  end

  it "returns an empty list for no packages" do
    expect(described_class.call([])).to eq([])
  end
end
