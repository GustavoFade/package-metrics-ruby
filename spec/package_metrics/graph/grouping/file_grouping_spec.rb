# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Graph::Grouping::FileGrouping do
  subject(:grouping) { described_class.new }

  it "uses the relative POSIX file path as the package name" do
    type = build(:type_definition, qualified_name: "Billing::Invoice",
                                   file_path: "lib/billing/invoice.rb")

    expect(grouping.package_name(type)).to eq("lib/billing/invoice.rb")
  end

  it "attributes references to the current file package" do
    names = grouping.source_package_names(
      source_namespace: "Billing",
      file_path: "lib/billing/invoice.rb",
      type_packages: {},
      packages: { "lib/billing/invoice.rb" => {} }
    )

    expect(names).to eq(["lib/billing/invoice.rb"])
  end
end
