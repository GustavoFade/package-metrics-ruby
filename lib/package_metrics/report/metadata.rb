# frozen_string_literal: true

module PackageMetrics
  module Report
    # Effective analysis configuration declared by the result (FR-017).
    class Metadata
      THRESHOLD_KEYS = %i[distance afferent efferent].freeze

      attr_reader :paths, :grouping, :excludes, :thresholds, :fail_above_distance

      def initialize(paths:, grouping:, excludes: [], thresholds: {}, fail_above_distance: nil)
        @paths = paths.map(&:to_s).freeze
        @grouping = grouping
        @excludes = excludes.map(&:to_s).sort.freeze
        @thresholds = build_thresholds(thresholds)
        @fail_above_distance = fail_above_distance
        freeze
      end

      private

      def build_thresholds(thresholds)
        THRESHOLD_KEYS.to_h do |key|
          [key, thresholds[key] || thresholds[key.to_s]]
        end.freeze
      end
    end
  end
end
