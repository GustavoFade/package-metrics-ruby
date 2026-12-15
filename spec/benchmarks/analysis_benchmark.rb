# frozen_string_literal: true

# On-demand performance benchmark (not part of the default RSpec suite).
#
# Generates a synthetic project with 1,000 Ruby files in a temporary directory
# and reports the parser, graph, metrics, export, and end-to-end stages.

require "benchmark/ips"
require "stringio"
require "tmpdir"

require "package_metrics"
require "package_metrics/mcp"

FILE_COUNT = 1_000

def generate_project(root)
  FILE_COUNT.times do |index|
    File.write(File.join(root, "pkg_#{index}.rb"), <<~RUBY)
      module Bench
        module Pkg#{index}
          module Port
            def call
              raise NotImplementedError
            end
          end

          class Service
            def call
              Bench::Pkg#{(index + 1) % FILE_COUNT}::Service
            end
          end
        end
      end
    RUBY
  end
end

def parse_project(root)
  sources = PackageMetrics::Parser::FileDiscovery.new(
    root: root, paths: ["."], excludes: []
  ).call

  sources.map do |source|
    content = source.read
    parsed = Prism.parse(content, filepath: source.relative_path)
    visitor = PackageMetrics::Parser::Visitor.new(relative_path: source.relative_path)
    parsed.value.accept(visitor)
    visitor
  end
end

def package_types
  (0...FILE_COUNT).to_h do |index|
    ["Bench::Pkg#{index}", { type_count: 2, abstract_type_count: 1 }]
  end
end

def dependencies
  (0...FILE_COUNT).map do |index|
    PackageMetrics::Graph::Dependency.new(
      source: "Bench::Pkg#{index}",
      target: "Bench::Pkg#{(index + 1) % FILE_COUNT}",
      origin: :constant
    )
  end
end

def build_packages(types)
  types.map do |name, counts|
    PackageMetrics::Graph::Package.new(
      name: name, **counts, afferent_coupling: 1, efferent_coupling: 1
    )
  end
end

def build_result(types, edges)
  graph = PackageMetrics::Graph::DependencyGraph.new(package_types: types, dependencies: edges)
  metadata = PackageMetrics::Report::Metadata.new(paths: ["lib"], grouping: :namespace)
  PackageMetrics::Report::AnalysisResult.new(metadata: metadata, packages: graph.packages.values)
end

Dir.mktmpdir("package_metrics_bench") do |root|
  generate_project(root)
  types = package_types
  edges = dependencies
  result = build_result(types, edges)

  mcp_log = StringIO.new
  mcp_service = PackageMetrics::Mcp::Service.new(working_directory: root, logger: mcp_log)

  puts "Synthetic project: #{FILE_COUNT} files / #{FILE_COUNT} packages"
  puts "HTML report size: #{PackageMetrics::Report::HtmlExporter.call(result).bytesize} bytes"
  puts

  Benchmark.ips do |x|
    x.config(time: 3, warmup: 1)
    x.report("parser") { parse_project(root) }
    x.report("graph (packages + couplings)") do
      PackageMetrics::Graph::DependencyGraph.new(package_types: types, dependencies: edges)
    end
    x.report("metrics (1000 packages)") { build_packages(types) }
    x.report("export (summary + json + csv)") do
      PackageMetrics::Report::Summary.call(result)
      PackageMetrics::Report::JsonExporter.call(result)
      PackageMetrics::Report::CsvExporter.call(result)
    end
    x.report("html export (1000 packages)") do
      PackageMetrics::Report::HtmlExporter.call(result)
    end
    x.report("end to end") { PackageMetrics.analyze(root) }
    x.report("mcp adapter (validate + payload + text)") do
      request = PackageMetrics::Mcp::Request.from({ paths: ["."] }, working_directory: root)
      PackageMetrics::Mcp::PathValidator.new(root: root, paths: request.paths).call
      gate = PackageMetrics::Mcp::Gate.new(result: result, fail_above_distance: nil)
      PackageMetrics::Report::Payload.call(result)
      PackageMetrics::Mcp::TextReport.call(result, warnings: [], gate: gate)
    end
    x.report("mcp service analyze (end to end)") { mcp_service.analyze(paths: ["."]) }
    x.compare!
  end
end
