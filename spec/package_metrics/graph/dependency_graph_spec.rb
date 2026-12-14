# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Graph::DependencyGraph do
  def dependency(source, target, origin: :constant)
    PackageMetrics::Graph::Dependency.new(source: source, target: target, origin: origin)
  end

  subject(:graph) do
    described_class.new(
      package_types: {
        "Billing" => { type_count: 1, abstract_type_count: 0 },
        "Core" => { type_count: 2, abstract_type_count: 1 },
        "Web" => { type_count: 1, abstract_type_count: 0 }
      },
      dependencies: dependencies
    )
  end

  let(:dependencies) do
    [
      dependency("Billing", "Core"),
      dependency("Web", "Billing"),
      dependency("Web", "Core")
    ]
  end

  it "counts distinct packages for efferent coupling" do
    expect(graph.dependencies_of("Web")).to contain_exactly("Billing", "Core")
    expect(graph.package("Web").efferent_coupling).to eq(2)
  end

  it "counts distinct packages for afferent coupling" do
    expect(graph.dependents_of("Core")).to contain_exactly("Billing", "Web")
    expect(graph.package("Core").afferent_coupling).to eq(2)
  end

  it "collapses duplicate edges with different origins" do
    duplicated = described_class.new(
      package_types: {
        "Billing" => { type_count: 1, abstract_type_count: 0 },
        "Core" => { type_count: 1, abstract_type_count: 0 }
      },
      dependencies: [dependency("Billing", "Core"), dependency("Billing", "Core", origin: :load)]
    )

    expect(duplicated.edges.length).to eq(1)
    expect(duplicated.package("Billing").efferent_coupling).to eq(1)
  end

  it "provides the packages sorted by name" do
    expect(graph.packages.keys).to eq(%w[Billing Core Web])
  end

  it "returns sorted dependency and dependent lists" do
    expect(graph.dependencies_of("Web")).to eq(%w[Billing Core])
    expect(graph.dependents_of("Core")).to eq(%w[Billing Web])
  end

  it "has no edges for isolated packages" do
    isolated = described_class.new(
      package_types: { "Solo" => { type_count: 1, abstract_type_count: 0 } },
      dependencies: []
    )

    expect(isolated.dependencies_of("Solo")).to be_empty
    expect(isolated.dependents_of("Solo")).to be_empty
    expect(isolated.package("Solo").instability).to eq(0.0)
  end

  it "answers edge queries in constant time" do
    expect(graph.edge?("Billing", "Core")).to be(true)
    expect(graph.edge?("Core", "Billing")).to be(false)
  end
end
