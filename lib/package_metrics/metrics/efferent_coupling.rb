# frozen_string_literal: true

module PackageMetrics
  module Metrics
    # Efferent coupling (Ce): distinct packages outside the package that it
    # depends on, as computed by the dependency graph.
    class EfferentCoupling
      def self.call(dependency_graph, package_name)
        dependency_graph.package(package_name).efferent_coupling
      end
    end
  end
end
