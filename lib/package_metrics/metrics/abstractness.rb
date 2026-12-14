# frozen_string_literal: true

require "package_metrics/graph/package"

module PackageMetrics
  module Metrics
    # Abstractness (A) = abstract_type_count / type_count.
    class Abstractness
      def self.call(type_count:, abstract_type_count:)
        Graph::Package.abstractness_for(
          type_count: type_count, abstract_type_count: abstract_type_count
        )
      end
    end
  end
end
