# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Graph::PackageBuilder do
  def type(qualified_name, file_path: "lib/example.rb", **attributes)
    namespace = qualified_name.split("::")[0..-2].join("::")
    build(:type_definition, qualified_name: qualified_name, namespace: namespace,
                            file_path: file_path, **attributes)
  end

  def namespace_only(qualified_name, file_path: "lib/example.rb")
    type(qualified_name, file_path: file_path, kind: :module, namespace_only: true, abstract: true)
  end

  def registry_with(*types)
    PackageMetrics::Graph::TypeRegistry.new.register_all(types)
  end

  subject(:builder) do
    described_class.new(registry: registry, grouping: PackageMetrics::Graph::Grouping::NamespaceGrouping.new)
  end

  describe "namespace grouping" do
    let(:registry) do
      registry_with(
        namespace_only("Billing"),
        type("Billing::Invoice", file_path: "lib/billing/invoice.rb"),
        type("Billing::Payment", file_path: "lib/billing/payment.rb"),
        type("RootType", kind: :module, abstract: true)
      )
    end

    it "groups types by their immediate namespace" do
      expect(builder.package_types).to eq(
        "Billing" => { type_count: 2, abstract_type_count: 0 },
        "(root)" => { type_count: 1, abstract_type_count: 1 }
      )
    end

    it "counts abstract types within the package" do
      registry = registry_with(
        type("Core::Port", kind: :module, abstract: true),
        type("Core::Adapter")
      )
      result = described_class.new(
        registry: registry, grouping: PackageMetrics::Graph::Grouping::NamespaceGrouping.new
      ).package_types

      expect(result["Core"]).to eq(type_count: 2, abstract_type_count: 1)
    end

    it "does not create packages for namespaces without their own types" do
      registry = registry_with(
        namespace_only("Audit"),
        namespace_only("Audit::V2"),
        type("Audit::V2::Entry")
      )
      result = described_class.new(
        registry: registry, grouping: PackageMetrics::Graph::Grouping::NamespaceGrouping.new
      ).package_types

      expect(result.keys).to eq(["Audit::V2"])
      expect(result["Audit::V2"]).to eq(type_count: 1, abstract_type_count: 0)
    end

    it "aggregates the same namespace across files" do
      expect(builder.packages_in_file("lib/billing/invoice.rb")).to eq(["Billing"])
      expect(builder.packages_in_file("lib/billing/payment.rb")).to eq(["Billing"])
    end

    it "maps a resolved type to its package" do
      invoice = registry.resolve("Billing::Invoice")

      expect(builder.package_of_type(invoice)).to eq("Billing")
    end

    it "resolves the source package from the reference namespace" do
      packages = builder.packages_for_source(
        file_path: "lib/billing/invoice.rb", source_namespace: "Billing"
      )

      expect(packages).to eq(["Billing"])
    end

    it "falls back to the packages defined in the file" do
      packages = builder.packages_for_source(
        file_path: "lib/billing/invoice.rb", source_namespace: "Unknown"
      )

      expect(packages).to eq(["Billing"])
    end

    it "returns no source package for a file without types" do
      expect(
        builder.packages_for_source(file_path: "lib/script.rb", source_namespace: "")
      ).to be_empty
    end
  end
end
