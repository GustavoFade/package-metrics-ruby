# frozen_string_literal: true

module PackageMetrics
  module Graph
    module Grouping
      # Default grouping: a type belongs to its immediate namespace. Types at
      # the root form the synthetic (root) package.
      class NamespaceGrouping
        ROOT_PACKAGE = "(root)"

        def package_name(type)
          type.namespace.empty? ? ROOT_PACKAGE : type.namespace
        end

        def source_package_names(source_namespace:, packages:, **_options)
          candidate = source_namespace.empty? ? ROOT_PACKAGE : source_namespace
          packages.key?(candidate) ? [candidate] : []
        end
      end
    end
  end
end
