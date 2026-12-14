# frozen_string_literal: true

require "package_metrics/version"
require "package_metrics/errors"
require "package_metrics/configuration"

require "package_metrics/parser/type_definition"
require "package_metrics/parser/method_definition"
require "package_metrics/parser/reference"
require "package_metrics/parser/load_directive"
require "package_metrics/parser/source_file"
require "package_metrics/parser/file_discovery"
require "package_metrics/parser/analyzed_file"
require "package_metrics/parser/visitor"

require "package_metrics/graph/type_registry"
require "package_metrics/graph/namespace_resolver"
require "package_metrics/graph/load_target_resolver"
require "package_metrics/graph/grouping/namespace_grouping"
require "package_metrics/graph/grouping/file_grouping"
require "package_metrics/graph/grouping/class_grouping"
require "package_metrics/graph/package"
require "package_metrics/graph/dependency"
require "package_metrics/graph/dependency_graph"
require "package_metrics/graph/package_builder"

require "package_metrics/metrics/calculator"
require "package_metrics/metrics/abstractness"
require "package_metrics/metrics/afferent_coupling"
require "package_metrics/metrics/efferent_coupling"
require "package_metrics/metrics/instability"
require "package_metrics/metrics/distance"
require "package_metrics/metrics/zone"

require "package_metrics/report/metadata"
require "package_metrics/report/overview"
require "package_metrics/report/ranking"
require "package_metrics/report/skipped_file"
require "package_metrics/report/threshold_status"
require "package_metrics/report/analysis_result"
require "package_metrics/report/payload"
require "package_metrics/report/summary"
require "package_metrics/report/json_exporter"
require "package_metrics/report/csv_exporter"
require "package_metrics/report/html/escaping"
require "package_metrics/report/html/chart_point"
require "package_metrics/report/html/package_view"
require "package_metrics/report/html/scatter_plot"
require "package_metrics/report/html/view"
require "package_metrics/report/html_exporter"

require "package_metrics/analysis"

# Static architecture metrics for Ruby projects.
module PackageMetrics
  # Analyzes one or more paths and returns an immutable AnalysisResult.
  def self.analyze(paths, root: Dir.pwd, config: nil)
    configuration = Configuration.resolve(normalize_paths(paths), config)
    Analysis.new(root: root, paths: configuration.paths, config: configuration).call
  end

  def self.normalize_paths(paths)
    Array(paths).map(&:to_s)
  end
  private_class_method :normalize_paths
end

require "package_metrics/cli"
