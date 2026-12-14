# frozen_string_literal: true

require "package_metrics/graph/package"

module PackageMetrics
  module Metrics
    # Instability (I) = Ce / (Ca + Ce), with a 0.0 guard when both are zero.
    class Instability
      def self.call(afferent_coupling:, efferent_coupling:)
        Graph::Package.instability_for(
          afferent_coupling: afferent_coupling, efferent_coupling: efferent_coupling
        )
      end
    end
  end
end
