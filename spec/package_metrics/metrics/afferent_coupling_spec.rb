# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Metrics::AfferentCoupling do
  subject(:graph) do
    PackageMetrics::Graph::DependencyGraph.new(
      package_types: {
        "Billing" => { type_count: 1, abstract_type_count: 0 },
        "Core" => { type_count: 1, abstract_type_count: 0 },
        "Web" => { type_count: 1, abstract_type_count: 0 },
        "Orphan" => { type_count: 1, abstract_type_count: 0 }
      },
      dependencies: [
        dependency("Billing", "Core"),
        dependency("Web", "Core"),
        dependency("Web", "Billing")
      ]
    )
  end

  def dependency(source, target)
    PackageMetrics::Graph::Dependency.new(source: source, target: target, origin: :constant)
  end

  it "counts the distinct packages that depend on the package" do
    expect(described_class.call(graph, "Core")).to eq(2)
    expect(described_class.call(graph, "Billing")).to eq(1)
  end

  it "returns zero for a package with no dependents" do
    expect(described_class.call(graph, "Orphan")).to eq(0)
    expect(described_class.call(graph, "Web")).to eq(0)
  end
end
