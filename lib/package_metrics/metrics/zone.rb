# frozen_string_literal: true

require "package_metrics/graph/package"

module PackageMetrics
  module Metrics
    # Main-sequence zone: pain, uselessness, or adequate.
    class Zone
      ZONE_DISTANCE_THRESHOLD = Graph::Package::ZONE_DISTANCE_THRESHOLD
      ZONE_MIDPOINT = Graph::Package::ZONE_MIDPOINT

      def self.call(abstractness:, instability:, distance:)
        Graph::Package.zone_for(
          abstractness: abstractness, instability: instability, distance: distance
        )
      end
    end
  end
end
