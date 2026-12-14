# frozen_string_literal: true

require "set"

require "package_metrics/graph/dependency"
require "package_metrics/graph/package"

module PackageMetrics
  module Graph
    # Holds the packages and the unique dependency edges, and exposes O(1)
    # dependency/dependent queries built while constructing the packages.
    class DependencyGraph
      attr_reader :packages, :edges

      def initialize(package_types:, dependencies:)
        @edges = Set.new(dependencies).freeze
        @dependencies_map = edge_map(@edges, :source, :target)
        @dependents_map = edge_map(@edges, :target, :source)
        @packages = build_packages(package_types)
        freeze
      end

      def package(name)
        @packages[name]
      end

      def dependencies_of(name)
        @packages.fetch(name).dependencies
      end

      def dependents_of(name)
        @packages.fetch(name).dependents
      end

      def edge?(source, target)
        @edges.include?(Dependency.new(source: source, target: target, origin: :constant))
      end

      private

      def edge_map(edges, key, value)
        map = Hash.new { |hash, name| hash[name] = [] }
        edges.each { |edge| map[edge.public_send(key)] << edge.public_send(value) }
        map
      end

      def build_packages(package_types)
        package_types.keys.sort.to_h do |name|
          counts = package_types.fetch(name)
          [name, build_package(name, counts)]
        end.freeze
      end

      def build_package(name, counts)
        Package.new(
          name: name,
          type_count: counts.fetch(:type_count),
          abstract_type_count: counts.fetch(:abstract_type_count),
          afferent_coupling: @dependents_map[name].uniq.size,
          efferent_coupling: @dependencies_map[name].uniq.size,
          dependencies: @dependencies_map[name],
          dependents: @dependents_map[name]
        )
      end
    end
  end
end
