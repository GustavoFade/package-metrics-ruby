# frozen_string_literal: true

require "prism"

require "package_metrics/errors"
require "package_metrics/configuration"
require "package_metrics/parser/analyzed_file"
require "package_metrics/parser/file_discovery"
require "package_metrics/parser/visitor"
require "package_metrics/graph/dependency"
require "package_metrics/graph/dependency_graph"
require "package_metrics/graph/grouping/namespace_grouping"
require "package_metrics/graph/grouping/file_grouping"
require "package_metrics/graph/grouping/class_grouping"
require "package_metrics/graph/load_target_resolver"
require "package_metrics/graph/namespace_resolver"
require "package_metrics/graph/package_builder"
require "package_metrics/graph/type_registry"
require "package_metrics/report/analysis_result"
require "package_metrics/report/metadata"
require "package_metrics/report/skipped_file"
require "package_metrics/report/summary"

module PackageMetrics
  # Application service orchestrating discovery, parsing, resolution, graph
  # construction, metrics, and the analysis result.
  class Analysis
    def initialize(root:, paths:, excludes: [], grouping: :namespace, config: nil)
      @root = File.expand_path(root.to_s)
      @paths = Array(paths).map(&:to_s)
      @config = config
      @excludes = Array(excludes) + config_excludes
      @grouping = (config_grouping || grouping).to_sym
      @thresholds = config_thresholds
      @fail_above_distance = config_fail_above_distance
    end

    def call
      validate_paths!

      analyzed = discovered_sources.map { |source| analyze_source(source) }
      registry = build_registry(analyzed)
      builder = Graph::PackageBuilder.new(registry: registry, grouping: grouping_strategy)
      dependencies = collect_dependencies(analyzed, registry, builder)
      graph = Graph::DependencyGraph.new(package_types: builder.package_types,
                                         dependencies: dependencies)

      Report::AnalysisResult.new(
        metadata: metadata,
        packages: graph.packages.values,
        skipped_files: skipped_files(analyzed)
      )
    end

    private

    def validate_paths!
      raise ConfigurationError, "paths cannot be empty" if @paths.empty?

      @paths.each do |path|
        raise PathError, "path not found: #{path}" unless File.exist?(File.expand_path(path, @root))
      end
    end

    def discovered_sources
      Parser::FileDiscovery.new(root: @root, paths: @paths, excludes: @excludes).call
    end

    def analyze_source(source)
      content = source.read
      return skipped_record(source) if content.nil?

      parse(source, content)
    end

    def parse(source, content)
      result = Prism.parse(content, filepath: source.relative_path)
      return skip_with_syntax_error(source, result) unless result.errors.empty?

      visitor = Parser::Visitor.new(relative_path: source.relative_path)
      result.value.accept(visitor)
      analyzed_record(source.relative_path, visitor)
    end

    def skip_with_syntax_error(source, result)
      source.mark_skipped(:syntax_error, sanitize(result.errors.first.message))
      skipped_record(source)
    end

    def skipped_record(source)
      Parser::AnalyzedFile.new(
        relative_path: source.relative_path,
        skip_reason: source.skip_reason,
        error_message: source.error_message
      )
    end

    def analyzed_record(relative_path, visitor)
      Parser::AnalyzedFile.new(
        relative_path: relative_path,
        types: visitor.types,
        methods: visitor.methods,
        references: visitor.references,
        load_directives: visitor.load_directives
      )
    end

    def build_registry(analyzed)
      Graph::TypeRegistry.new.register_all(analyzed.flat_map(&:types))
    end

    def collect_dependencies(analyzed, registry, builder)
      files = analyzed.reject(&:skipped?)
      resolver = Graph::NamespaceResolver.new(registry)
      load_resolver = Graph::LoadTargetResolver.new(
        root: @root,
        analysis_paths: @paths,
        relative_paths: files.map(&:relative_path)
      )

      files.flat_map do |file|
        constant_dependencies(file, resolver, builder) +
          load_dependencies(file, load_resolver, builder)
      end
    end

    def constant_dependencies(file, resolver, builder)
      file.references.each_with_object([]) do |reference, edges|
        target = target_package(reference, resolver, builder)
        next unless target

        sources = builder.packages_for_source(
          file_path: reference.file_path, source_namespace: reference.source_namespace
        )
        edges.concat(edges_between(sources, [target], :constant))
      end
    end

    def target_package(reference, resolver, builder)
      type = resolver.resolve(reference)
      builder.package_of_type(type) if type
    end

    def load_dependencies(file, load_resolver, builder)
      sources = builder.packages_in_file(file.relative_path)
      return [] if sources.empty?

      file.load_directives.each_with_object([]) do |directive, edges|
        resolved = load_resolver.resolve(directive)
        resolved.resolved_paths.each do |path|
          edges.concat(edges_between(sources, builder.packages_in_file(path), :load))
        end
      end
    end

    def edges_between(sources, targets, origin)
      sources.product(targets).reject { |source, target| source == target }.map do |source, target|
        Graph::Dependency.new(source: source, target: target, origin: origin)
      end
    end

    def grouping_strategy
      case @grouping
      when :namespace then Graph::Grouping::NamespaceGrouping.new
      when :file then Graph::Grouping::FileGrouping.new
      when :class then Graph::Grouping::ClassGrouping.new
      else raise ConfigurationError, "unsupported grouping: #{@grouping}"
      end
    end

    def skipped_files(analyzed)
      analyzed.select(&:skipped?).map do |file|
        Report::SkippedFile.new(path: file.relative_path, reason: file.skip_reason,
                                message: file.error_message)
      end
    end

    def metadata
      Report::Metadata.new(
        paths: @paths,
        grouping: @grouping,
        excludes: @excludes,
        thresholds: @thresholds,
        fail_above_distance: @fail_above_distance
      )
    end

    def config_value(key)
      return nil unless @config.is_a?(Hash)

      @config[key] || @config[key.to_s]
    end

    def config_excludes
      return @config.excludes if @config.is_a?(Configuration)

      Array(config_value(:exclude) || config_value(:excludes))
    end

    def config_grouping
      return @config.grouping if @config.is_a?(Configuration)

      config_value(:grouping)
    end

    def config_thresholds
      return @config.thresholds if @config.is_a?(Configuration)

      config_value(:thresholds) || {}
    end

    def config_fail_above_distance
      return @config.fail_above_distance if @config.is_a?(Configuration)

      config_value(:fail_above_distance)
    end

    def sanitize(message)
      return message if @root.empty?

      message.to_s.gsub(@root, "")
    end
  end
end
