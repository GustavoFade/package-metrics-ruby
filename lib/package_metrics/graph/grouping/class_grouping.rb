# frozen_string_literal: true

module PackageMetrics
  module Graph
    module Grouping
      # Groups each type into its own package, named by the qualified name (or
      # the synthetic id for anonymous types).
      class ClassGrouping
        def package_name(type)
          type.qualified_name || type.synthetic_id
        end

        def source_package_names(source_namespace:, type_packages:, **_options)
          package = type_packages[source_namespace]
          package ? [package] : []
        end
      end
    end
  end
end
