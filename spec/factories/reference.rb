# frozen_string_literal: true

FactoryBot.define do
  factory :reference, class: "PackageMetrics::Parser::Reference" do
    initialize_with { new(**attributes) }

    raw_name { "Core::Registry" }
    absolute { false }
    lexical_nesting { ["Billing::Ledger", "Billing"] }
    source_namespace { "Billing" }
    file_path { "lib/billing.rb" }
    line { 5 }
  end
end
