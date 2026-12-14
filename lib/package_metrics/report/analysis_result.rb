# frozen_string_literal: true

require "package_metrics/version"

require "package_metrics/report/metadata"
require "package_metrics/report/overview"
require "package_metrics/report/ranking"
require "package_metrics/report/skipped_file"
require "package_metrics/report/threshold_status"

module PackageMetrics
  module Report
    # Immutable data contract (FR-010) consumed by the summary, exporters, and
    # the future frontend. It does not know about JSON/CSV serialization.
    class AnalysisResult
      SCHEMA_VERSION = "1.0"

      attr_reader :schema_version, :tool_version, :metadata, :overview, :packages, :ranking,
                  :skipped_files, :threshold_statuses

      def initialize(metadata:, packages:, skipped_files: [], threshold_statuses: [], overview: nil)
        @metadata = metadata
        @packages = packages.sort_by(&:name).freeze
        @skipped_files = skipped_files.sort_by(&:path).freeze
        @overview = overview || Overview.new(
          packages: @packages,
          skipped_files: @skipped_files,
          distance_threshold: metadata.thresholds[:distance]
        )
        @ranking = Ranking.call(@packages).freeze
        @threshold_statuses = build_statuses(threshold_statuses)
        @schema_version = SCHEMA_VERSION
        @tool_version = PackageMetrics::VERSION
        freeze
      end

      def package(name)
        @packages.find { |candidate| candidate.name == name }
      end

      private

      def build_statuses(threshold_statuses)
        return threshold_statuses.freeze unless threshold_statuses.empty?

        ThresholdStatus.for_packages(@packages, @metadata.thresholds).freeze
      end
    end
  end
end
