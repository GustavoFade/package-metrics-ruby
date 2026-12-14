# frozen_string_literal: true

FactoryBot.define do
  factory :dependency_graph, class: "PackageMetrics::Graph::DependencyGraph" do
    initialize_with { new(**attributes) }

    package_types do
      {
        "Billing" => { type_count: 1, abstract_type_count: 0 },
        "Core" => { type_count: 1, abstract_type_count: 0 }
      }
    end
    dependencies { [] }
  end
end
