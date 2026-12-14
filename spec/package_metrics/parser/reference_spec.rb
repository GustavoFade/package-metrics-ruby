# frozen_string_literal: true

require "spec_helper"

RSpec.describe PackageMetrics::Parser::Reference do
  subject(:reference) { build(:reference) }

  it "exposes the reference data" do
    expect(reference).to have_attributes(
      raw_name: "Core::Registry",
      absolute: false,
      lexical_nesting: ["Billing::Ledger", "Billing"],
      source_namespace: "Billing",
      file_path: "lib/billing.rb",
      line: 5
    )
  end

  it "is frozen, including the nesting list" do
    expect(reference).to be_frozen
    expect(reference.lexical_nesting).to be_frozen
  end

  describe "#absolute?" do
    it "reflects the absolute flag" do
      expect(reference).not_to be_absolute
      expect(build(:reference, absolute: true)).to be_absolute
    end
  end
end
