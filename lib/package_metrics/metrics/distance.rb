# frozen_string_literal: true

require "package_metrics/graph/package"

module PackageMetrics
  module Metrics
    # Distance from the main sequence (D) = |A + I - 1|.
    class Distance
      def self.call(abstractness:, instability:)
        Graph::Package.distance_for(abstractness: abstractness, instability: instability)
      end
    end
  end
end
