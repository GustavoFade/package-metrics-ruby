# frozen_string_literal: true

FactoryBot.define do
  factory :analysis_result, class: "PackageMetrics::Report::AnalysisResult" do
    initialize_with { new(**attributes) }

    metadata do
      PackageMetrics::Report::Metadata.new(paths: ["lib"], grouping: :namespace)
    end
    packages { [] }
    skipped_files { [] }
  end
end
