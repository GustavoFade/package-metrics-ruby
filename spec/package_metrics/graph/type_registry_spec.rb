# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Graph::TypeRegistry do
  subject(:registry) { described_class.new }

  def type(qualified_name, **attributes)
    namespace = qualified_name.split("::")[0..-2].join("::")
    build(:type_definition, qualified_name: qualified_name, namespace: namespace, **attributes)
  end

  it "registers a named type by qualified name" do
    invoice = type("Billing::Invoice")

    registry.add(invoice)

    expect(registry.resolve("Billing::Invoice")).to eq(invoice)
    expect(registry.size).to eq(1)
  end

  it "merges reopenings from different files" do
    first = type("Billing::Invoice", abstract_instance_methods: 0,
                                     concrete_public_instance_methods: 1, abstract: false)
    reopened = type("Billing::Invoice", file_path: "lib/reopened.rb",
                                        abstract_instance_methods: 1,
                                        concrete_public_instance_methods: 0,
                                        abstract: true)

    registry.add(first)
    registry.add(reopened)

    expect(registry.size).to eq(1)
    expect(registry.resolve("Billing::Invoice").abstract_instance_methods).to eq(1)
    expect(registry.resolve("Billing::Invoice").concrete_public_instance_methods).to eq(1)
  end

  it "registers anonymous types individually" do
    first = build(:type_definition, :anonymous, synthetic_id: "lib/a.rb:1:0")
    second = build(:type_definition, :anonymous, synthetic_id: "lib/a.rb:2:0")

    registry.add(first)
    registry.add(second)

    expect(registry.size).to eq(2)
  end

  describe "#resolve" do
    before do
      registry.add(type("Billing"))
      registry.add(type("Billing::Invoice"))
    end

    it "resolves an exact qualified name" do
      expect(registry.resolve("Billing::Invoice").qualified_name).to eq("Billing::Invoice")
    end

    it "resolves the longest defined prefix" do
      expect(registry.resolve("Billing::Invoice::Line").qualified_name).to eq("Billing::Invoice")
    end

    it "returns nil for unknown names" do
      expect(registry.resolve("External::Thing")).to be_nil
    end

    it "returns nil for an empty name" do
      expect(registry.resolve("")).to be_nil
    end
  end

  describe "#types_in_namespace" do
    it "returns the types directly contained in a namespace" do
      registry.add(type("Billing"))
      registry.add(type("Billing::Invoice"))
      registry.add(type("Billing::Payment"))
      registry.add(type("Shipping::Label"))

      names = registry.types_in_namespace("Billing").map(&:qualified_name)

      expect(names).to contain_exactly("Billing::Invoice", "Billing::Payment")
    end
  end

  describe "#counted_types" do
    it "excludes namespace-only modules" do
      registry.add(type("Billing", kind: :module, namespace_only: true, abstract: true))
      registry.add(type("Billing::Invoice"))

      expect(registry.counted_types.map(&:qualified_name)).to eq(["Billing::Invoice"])
    end
  end

  it "exposes registration order-independent, sorted types" do
    registry.add(type("Zeta"))
    registry.add(type("Alpha"))

    expect(registry.counted_types.map(&:qualified_name)).to eq(%w[Alpha Zeta])
  end

  it "exposes all registered types, including namespaces" do
    registry.add(type("Billing", kind: :module, namespace_only: true, abstract: true))
    registry.add(type("Billing::Invoice"))

    expect(registry.all_types.map(&:qualified_name)).to eq(%w[Billing Billing::Invoice])
  end

  it "iterates over the registered types" do
    registry.add(type("Billing::Invoice"))
    registry.add(type("Billing::Payment"))

    names = registry.each.to_a.map(&:qualified_name)

    expect(names).to contain_exactly("Billing::Invoice", "Billing::Payment")
  end
end
