# frozen_string_literal: true

FactoryBot.define do
  factory :type_definition, class: "PackageMetrics::Parser::TypeDefinition" do
    initialize_with { new(**attributes) }

    qualified_name { "Billing::Invoice" }
    sequence(:synthetic_id) { |n| "lib/billing.rb:#{n}:Billing::Invoice" }
    kind { :class }
    namespace { "Billing" }
    file_path { "lib/billing.rb" }
    line { 3 }
    abstract { false }
    abstract_instance_methods { 0 }
    concrete_public_instance_methods { 1 }
    namespace_only { false }

    trait :anonymous do
      qualified_name { nil }
      sequence(:synthetic_id) { |n| "lib/anonymous.rb:#{n}:0" }
      namespace { "" }
    end

    trait :namespace_only do
      kind { :module }
      abstract { true }
      abstract_instance_methods { 0 }
      concrete_public_instance_methods { 0 }
      namespace_only { true }
    end
  end
end
