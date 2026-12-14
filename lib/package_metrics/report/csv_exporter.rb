# frozen_string_literal: true

require "csv"

module PackageMetrics
  module Report
    # Stable CSV export: one row per package, RFC 4180 quoting, UTF-8.
    class CsvExporter
      HEADER = %w[
        package type_count abstract_type_count afferent_coupling efferent_coupling
        abstractness instability distance zone dependencies dependents
        distance_status afferent_status efferent_status
      ].freeze
      LIST_SEPARATOR = ";"
      ROW_SEPARATOR = "\n"

      STATUS_METRICS = %i[distance afferent efferent].freeze

      def self.call(result)
        statuses = status_index(result)

        CSV.generate(row_sep: ROW_SEPARATOR, quote_empty: false) do |csv|
          csv << HEADER
          result.packages.each { |package| csv << row(package, statuses) }
        end
      end

      def self.status_index(result)
        result.threshold_statuses.to_h do |status|
          [[status.package_name, status.metric], status.status.to_s]
        end
      end
      private_class_method :status_index

      def self.row(package, statuses)
        counts(package) + metrics(package) + lists(package) + statuses_for(package, statuses)
      end
      private_class_method :row

      def self.counts(package)
        [
          package.name, package.type_count, package.abstract_type_count,
          package.afferent_coupling, package.efferent_coupling
        ]
      end
      private_class_method :counts

      def self.metrics(package)
        [decimal(package.abstractness), decimal(package.instability), decimal(package.distance)]
      end
      private_class_method :metrics

      def self.lists(package)
        [
          package.zone,
          package.dependencies.join(LIST_SEPARATOR),
          package.dependents.join(LIST_SEPARATOR)
        ]
      end
      private_class_method :lists

      def self.statuses_for(package, statuses)
        STATUS_METRICS.map do |metric|
          statuses.fetch([package.name, metric], "not_configured")
        end
      end
      private_class_method :statuses_for

      def self.decimal(value)
        format("%.4f", value)
      end
      private_class_method :decimal
    end
  end
end
