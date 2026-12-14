# frozen_string_literal: true

FactoryBot.define do
  factory :package, class: "PackageMetrics::Graph::Package" do
    initialize_with { new(**attributes) }

    name { "Billing" }
    type_count { 2 }
    abstract_type_count { 1 }
    afferent_coupling { 1 }
    efferent_coupling { 1 }
    dependencies { [] }
    dependents { [] }
  end
end
