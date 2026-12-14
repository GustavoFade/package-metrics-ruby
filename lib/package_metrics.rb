# frozen_string_literal: true

require "package_metrics/version"
require "package_metrics/errors"

require "package_metrics/parser/type_definition"
require "package_metrics/parser/method_definition"
require "package_metrics/parser/reference"
require "package_metrics/parser/load_directive"
require "package_metrics/parser/source_file"
require "package_metrics/parser/file_discovery"
require "package_metrics/parser/analyzed_file"
require "package_metrics/parser/visitor"

require "package_metrics/graph/type_registry"

# Static architecture metrics for Ruby projects.
module PackageMetrics
end
