# frozen_string_literal: true

module PackageMetrics
  module Report
    # Per-package status against one configured metric threshold.
    class ThresholdStatus
      METRICS = %i[distance afferent efferent].freeze

      attr_reader :package_name, :metric, :limit, :value, :status

      def initialize(package_name:, metric:, limit:, value:)
        raise ArgumentError, "unknown metric: #{metric.inspect}" unless METRICS.include?(metric)

        @package_name = package_name
        @metric = metric
        @limit = limit
        @value = value
        @status = compute_status
        freeze
      end

      def self.for_package(package, thresholds)
        [
          build(package, :distance, thresholds[:distance], package.distance),
          build(package, :afferent, thresholds[:afferent], package.afferent_coupling),
          build(package, :efferent, thresholds[:efferent], package.efferent_coupling)
        ]
      end

      def self.for_packages(packages, thresholds)
        packages.sort_by(&:name).flat_map { |package| for_package(package, thresholds) }
      end

      def self.build(package, metric, limit, value)
        new(package_name: package.name, metric: metric, limit: limit, value: value)
      end
      private_class_method :build

      private

      def compute_status
        return :not_configured if @limit.nil?

        @value > @limit ? :exceeded : :ok
      end
    end
  end
end
