# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Graph::Grouping::ClassGrouping do
  subject(:grouping) { described_class.new }

  it "uses the qualified name as the package name" do
    type = build(:type_definition, qualified_name: "Billing::Invoice")

    expect(grouping.package_name(type)).to eq("Billing::Invoice")
  end

  it "uses the synthetic id for anonymous types" do
    type = build(:type_definition, :anonymous, synthetic_id: "lib/anonymous.rb:2:0")

    expect(grouping.package_name(type)).to eq("lib/anonymous.rb:2:0")
  end

  it "attributes references to the containing type package" do
    names = grouping.source_package_names(
      source_namespace: "Billing",
      file_path: "lib/billing.rb",
      type_packages: { "Billing" => "Billing::Ledger" },
      packages: { "Billing::Ledger" => {} }
    )

    expect(names).to eq(["Billing::Ledger"])
  end

  it "returns no source package for an unknown namespace" do
    names = grouping.source_package_names(
      source_namespace: "Unknown",
      file_path: "lib/script.rb",
      type_packages: {},
      packages: {}
    )

    expect(names).to be_empty
  end
end
