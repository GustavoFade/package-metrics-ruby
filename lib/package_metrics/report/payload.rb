# frozen_string_literal: true

require "package_metrics/report/threshold_status"

module PackageMetrics
  module Report
    # Single data source for the documented analysis payload (schema version
    # 1.0). Shared by the JSON exporter and the embedded report data so the two
    # can never drift apart.
    class Payload
      THRESHOLD_KEYS = %i[distance afferent efferent].freeze

      # @param result [PackageMetrics::Report::AnalysisResult]
      # @return [Hash{String => Object}] the schema-1.0 payload
      # @since 0.2.0
      def self.call(result)
        {
          "schema_version" => result.schema_version,
          "tool_version" => result.tool_version,
          "analysis" => analysis(result.metadata),
          "overview" => overview(result.overview),
          "packages" => result.packages.map { |package| package_hash(package) },
          "ranking" => result.ranking.to_a,
          "skipped_files" => result.skipped_files.map { |file| skipped_hash(file) },
          "threshold_statuses" => result.threshold_statuses.map { |status| status_hash(status) }
        }
      end

      def self.analysis(metadata)
        {
          "paths" => metadata.paths.to_a,
          "grouping" => metadata.grouping.to_s,
          "excludes" => metadata.excludes.to_a,
          "thresholds" => thresholds_hash(metadata.thresholds),
          "fail_above_distance" => metadata.fail_above_distance
        }
      end
      private_class_method :analysis

      def self.thresholds_hash(thresholds)
        THRESHOLD_KEYS.to_h { |key| [key.to_s, thresholds[key]] }
      end
      private_class_method :thresholds_hash

      def self.overview(overview)
        {
          "package_count" => overview.package_count,
          "average_distance" => overview.average_distance,
          "packages_above_distance" => overview.packages_above_distance,
          "skipped_file_count" => overview.skipped_file_count,
          "zone_counts" => overview.zone_counts.transform_keys(&:to_s)
        }
      end
      private_class_method :overview

      def self.package_hash(package)
        {
          "name" => package.name,
          "type_count" => package.type_count,
          "abstract_type_count" => package.abstract_type_count,
          "afferent_coupling" => package.afferent_coupling,
          "efferent_coupling" => package.efferent_coupling,
          "abstractness" => package.abstractness,
          "instability" => package.instability,
          "distance" => package.distance,
          "zone" => package.zone.to_s,
          "dependencies" => package.dependencies.to_a,
          "dependents" => package.dependents.to_a
        }
      end
      private_class_method :package_hash

      def self.skipped_hash(file)
        { "path" => file.path, "reason" => file.reason.to_s, "message" => file.message }
      end
      private_class_method :skipped_hash

      def self.status_hash(status)
        {
          "package" => status.package_name,
          "metric" => status.metric.to_s,
          "limit" => status.limit,
          "value" => status.value,
          "status" => status.status.to_s
        }
      end
      private_class_method :status_hash
    end
  end
end
