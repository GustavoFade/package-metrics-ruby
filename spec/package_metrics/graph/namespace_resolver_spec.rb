# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Graph::NamespaceResolver do
  def type(qualified_name, **attributes)
    namespace = qualified_name.split("::")[0..-2].join("::")
    build(:type_definition, qualified_name: qualified_name, namespace: namespace,
                            file_path: "lib/#{qualified_name.tr('::', '/')}.rb", **attributes)
  end

  def registry_with(*types)
    PackageMetrics::Graph::TypeRegistry.new.register_all(types)
  end

  def reference(raw_name:, lexical_nesting: [], absolute: false)
    build(:reference, raw_name: raw_name, absolute: absolute, lexical_nesting: lexical_nesting)
  end

  subject(:resolver) { described_class.new(registry) }

  let(:registry) do
    registry_with(
      type("Shop::Billing::Registry"),
      type("Shop::Billing::Invoice"),
      type("Core"),
      type("Core::Registry")
    )
  end

  it "resolves a relative reference from the innermost lexical nesting outward" do
    resolved = resolver.resolve(
      reference(raw_name: "Registry", lexical_nesting: ["Shop::Billing::Invoice", "Shop::Billing"])
    )

    expect(resolved.qualified_name).to eq("Shop::Billing::Registry")
  end

  it "falls back to the root scope" do
    resolved = resolver.resolve(reference(raw_name: "Core", lexical_nesting: ["Shop"]))

    expect(resolved.qualified_name).to eq("Core")
  end

  it "resolves absolute references from the root regardless of nesting" do
    resolved = resolver.resolve(
      reference(raw_name: "Core::Registry", lexical_nesting: ["Shop::Billing"], absolute: true)
    )

    expect(resolved.qualified_name).to eq("Core::Registry")
  end

  it "resolves the longest defined prefix" do
    resolved = resolver.resolve(
      reference(raw_name: "Registry::Entry", lexical_nesting: ["Shop::Billing"])
    )

    expect(resolved.qualified_name).to eq("Shop::Billing::Registry")
  end

  it "returns nil for external names" do
    resolved = resolver.resolve(reference(raw_name: "JSON", lexical_nesting: ["Shop"]))

    expect(resolved).to be_nil
  end

  it "returns nil for an unknown multi-segment path" do
    resolved = resolver.resolve(reference(raw_name: "Unknown::Thing"))

    expect(resolved).to be_nil
  end

  it "does not resolve namespace-only modules" do
    namespace_only = type("Shop::Billing", kind: :module, namespace_only: true, abstract: true)
    registry = registry_with(namespace_only)

    resolved = described_class.new(registry).resolve(
      reference(raw_name: "Billing", lexical_nesting: ["Shop"])
    )

    expect(resolved).to be_nil
  end

  it "memoizes resolution per reference" do
    spy_registry = instance_double(PackageMetrics::Graph::TypeRegistry, resolve_exact: nil)
    memoized = described_class.new(spy_registry)
    reference = reference(raw_name: "Core", lexical_nesting: [])

    memoized.resolve(reference)
    memoized.resolve(reference)

    expect(spy_registry).to have_received(:resolve_exact).once
  end

  it "distinguishes references with different nesting" do
    first = reference(raw_name: "Registry", lexical_nesting: ["Shop::Billing"])
    second = reference(raw_name: "Registry", lexical_nesting: [])

    expect(resolver.resolve(first)).not_to be_nil
    expect(resolver.resolve(second)).to be_nil
  end
end
