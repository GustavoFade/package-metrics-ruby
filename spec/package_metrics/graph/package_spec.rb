# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Graph::Package do
  def build_package(**attributes)
    build(:package, **attributes)
  end

  describe "derived metrics" do
    it "calculates abstractness, instability, and distance" do
      package = build_package(type_count: 2, abstract_type_count: 1,
                              afferent_coupling: 1, efferent_coupling: 1)

      expect(package.abstractness).to eq(0.5)
      expect(package.instability).to eq(0.5)
      expect(package.distance).to eq(0.0)
      expect(package.zone).to eq(:adequate)
    end

    it "uses zero instability when there are no couplings" do
      package = build_package(type_count: 2, abstract_type_count: 1,
                              afferent_coupling: 0, efferent_coupling: 0)

      expect(package.instability).to eq(0.0)
      expect(package.distance).to eq(0.5)
    end

    it "rounds the metrics to four decimal places" do
      package = build_package(type_count: 3, abstract_type_count: 1,
                              afferent_coupling: 0, efferent_coupling: 2)

      expect(package.abstractness).to eq(0.3333)
      expect(package.instability).to eq(1.0)
      expect(package.distance).to eq(0.3333)
    end

    it "identifies the zone of pain" do
      package = build_package(type_count: 1, abstract_type_count: 0,
                              afferent_coupling: 3, efferent_coupling: 0)

      expect(package.distance).to eq(1.0)
      expect(package.zone).to eq(:pain)
    end

    it "identifies the zone of uselessness" do
      package = build_package(type_count: 1, abstract_type_count: 1,
                              afferent_coupling: 0, efferent_coupling: 1)

      expect(package.distance).to eq(1.0)
      expect(package.zone).to eq(:uselessness)
    end
  end

  describe "invariants" do
    it "rejects a type count below one" do
      expect { build_package(type_count: 0) }.to raise_error(ArgumentError)
    end

    it "rejects an abstract type count above the type count" do
      expect { build_package(type_count: 1, abstract_type_count: 2) }
        .to raise_error(ArgumentError)
    end

    it "rejects negative couplings" do
      expect { build_package(efferent_coupling: -1) }.to raise_error(ArgumentError)
    end

    it "sorts dependencies and dependents" do
      package = build_package(dependencies: %w[Zeta Alpha], dependents: %w[Web Admin])

      expect(package.dependencies).to eq(%w[Alpha Zeta])
      expect(package.dependents).to eq(%w[Admin Web])
    end

    it "is frozen, including its lists" do
      package = build_package(dependencies: %w[Core])

      expect(package).to be_frozen
      expect(package.dependencies).to be_frozen
      expect(package.dependents).to be_frozen
    end
  end
end
