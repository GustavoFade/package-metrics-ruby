# frozen_string_literal: true

require "package_metrics/graph/grouping/namespace_grouping"

module PackageMetrics
  module Graph
    # Groups registered types into packages through an injected grouping
    # strategy and maps types, files, and reference origins to package names.
    class PackageBuilder
      ROOT_PACKAGE = Grouping::NamespaceGrouping::ROOT_PACKAGE

      def initialize(registry:, grouping:)
        @grouping = grouping
        @package_types = {}
        @type_packages = {}
        @file_packages = Hash.new { |hash, key| hash[key] = [] }
        build_index(registry.counted_types)
      end

      def package_types
        @package_types.sort.to_h
      end

      def packages_in_file(file_path)
        @file_packages.fetch(file_path, []).uniq.sort
      end

      def package_of_type(type)
        @type_packages[type_key(type)]
      end

      def packages_for_source(file_path:, source_namespace:)
        file_packages = packages_in_file(file_path)
        return [] if file_packages.empty?

        names = @grouping.source_package_names(
          source_namespace: source_namespace,
          file_path: file_path,
          type_packages: @type_packages,
          packages: @package_types
        )
        matching = names.select { |name| file_packages.include?(name) }
        matching.empty? ? file_packages : matching
      end

      private

      def build_index(types)
        types.each { |type| register(type) }
      end

      def register(type)
        package = @grouping.package_name(type)
        @type_packages[type_key(type)] = package
        @file_packages[type.file_path] << package
        count_type(package, type)
      end

      def count_type(package, type)
        counts = (@package_types[package] ||= { type_count: 0, abstract_type_count: 0 })
        counts[:type_count] += 1
        counts[:abstract_type_count] += 1 if type.abstract?
      end

      def type_key(type)
        type.qualified_name || type.synthetic_id
      end
    end
  end
end
