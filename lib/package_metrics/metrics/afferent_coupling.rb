# frozen_string_literal: true

module PackageMetrics
  module Metrics
    # Afferent coupling (Ca): distinct packages outside the package that depend
    # on it, as computed by the dependency graph.
    class AfferentCoupling
      def self.call(dependency_graph, package_name)
        dependency_graph.package(package_name).afferent_coupling
      end
    end
  end
end
