# frozen_string_literal: true

require "package_metrics/report/skipped_file"

module PackageMetrics
  module Report
    # Totals and averages derived from the packages and skipped files.
    class Overview
      ZONES = %i[pain uselessness adequate].freeze
      ROUNDING = 4

      attr_reader :package_count, :average_distance, :packages_above_distance,
                  :skipped_file_count, :zone_counts

      def initialize(packages:, skipped_files:, distance_threshold: nil)
        @package_count = packages.length
        @average_distance = compute_average_distance(packages)
        @packages_above_distance = count_above_distance(packages, distance_threshold)
        @skipped_file_count = skipped_files.length
        @zone_counts = count_zones(packages)
        freeze
      end

      private

      def compute_average_distance(packages)
        return 0.0 if packages.empty?

        (packages.sum(&:distance) / packages.length).round(ROUNDING)
      end

      def count_above_distance(packages, threshold)
        return 0 if threshold.nil?

        packages.count { |package| package.distance > threshold }
      end

      def count_zones(packages)
        ZONES.to_h { |zone| [zone, packages.count { |package| package.zone == zone }] }.freeze
      end
    end
  end
end
