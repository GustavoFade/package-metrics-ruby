# frozen_string_literal: true

module PackageMetrics
  module Mcp
    # Structured distance-gate outcome derived from an analysis result.
    class Gate
      attr_reader :threshold, :packages_above_distance

      # @param result [PackageMetrics::Report::AnalysisResult]
      # @param fail_above_distance [Float, nil] gate threshold
      # @since 0.3.0
      def initialize(result:, fail_above_distance: nil)
        @result = result
        @threshold = fail_above_distance
        @packages_above_distance = offending_packages
      end

      # @return [Boolean] whether a gate threshold was configured
      # @since 0.3.0
      def configured?
        !threshold.nil?
      end

      # @return [Boolean] whether any package exceeds the threshold
      # @since 0.3.0
      def violated?
        packages_above_distance.any?
      end

      # @return [Hash{String => Object}] the documented gate outcome
      # @since 0.3.0
      def to_h
        {
          "configured" => configured?,
          "threshold" => threshold,
          "violated" => violated?,
          "packages_above_distance" => packages_above_distance
        }
      end

      private

      def offending_packages
        return [] unless configured?

        @result.ranking.select do |name|
          @result.package(name).distance > threshold
        end
      end
    end
  end
end
