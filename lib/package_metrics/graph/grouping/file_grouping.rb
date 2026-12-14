# frozen_string_literal: true

module PackageMetrics
  module Graph
    module Grouping
      # Groups each type into the package named by its relative file path.
      class FileGrouping
        def package_name(type)
          type.file_path
        end

        def source_package_names(file_path:, **_)
          [file_path]
        end
      end
    end
  end
end
