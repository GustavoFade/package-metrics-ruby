# frozen_string_literal: true

require "pathname"

require "package_metrics/parser/load_directive"

module PackageMetrics
  module Graph
    # Resolves load directives to in-scope relative paths. It never touches the
    # analyzed project's code: only the discovered file list is queried.
    class LoadTargetResolver
      RUBY_SUFFIX = ".rb"

      def initialize(root:, analysis_paths:, relative_paths:)
        @root = Pathname.new(File.expand_path(root.to_s))
        @analysis_paths = Array(analysis_paths).map(&:to_s)
        @relative_paths = Array(relative_paths).map(&:to_s).sort
      end

      def resolve(directive)
        return resolution(directive, :dynamic, []) if directive.raw_path.nil?

        case directive.kind
        when :require_relative then resolve_relative(directive)
        when :require then resolve_require(directive)
        when :require_all then resolve_require_all(directive)
        end
      end

      private

      def resolve_relative(directive)
        candidate = relative_candidate(directive)
        return resolution(directive, :exact, [candidate]) if @relative_paths.include?(candidate)

        resolution(directive, :unresolved, [])
      end

      def relative_candidate(directive)
        raw_path = ruby_path(directive.raw_path)
        return relative_to_root(raw_path) if raw_path.start_with?("/")

        normalize(File.join(File.dirname(directive.file_path), raw_path))
      end

      def resolve_require(directive)
        required = required_path(directive)
        exact = require_candidates(required).find do |candidate|
          @relative_paths.include?(candidate)
        end
        return resolution(directive, :exact, [exact]) if exact

        suffixes = @relative_paths.select do |path|
          path == required || path.end_with?("/#{required}")
        end
        return resolution(directive, :unresolved, []) unless suffixes.length == 1

        resolution(directive, :suffix, suffixes)
      end

      def required_path(directive)
        path = ruby_path(directive.raw_path)
        return relative_to_root(path) if path.start_with?("/")

        normalize(path)
      end

      def require_candidates(required)
        @analysis_paths.map { |path| normalize(File.join(path, required)) } + [required]
      end

      def resolve_require_all(directive)
        directories(directive).each do |directory|
          files = files_under(directory)
          return resolution(directive, :directory, files) unless files.empty?
        end

        resolution(directive, :unresolved, [])
      end

      def directories(directive)
        bases = [File.dirname(directive.file_path)] + @analysis_paths
        bases.map { |base| normalize(File.join(base, directive.raw_path)) }
      end

      def files_under(directory)
        prefix = directory == "." ? "" : "#{directory}/"
        @relative_paths.select { |path| path.start_with?(prefix) }.sort
      end

      def ruby_path(path)
        path.end_with?(RUBY_SUFFIX) ? path : "#{path}#{RUBY_SUFFIX}"
      end

      def normalize(path)
        Pathname.new(path).cleanpath.to_s
      end

      def relative_to_root(path)
        Pathname.new(File.expand_path(path, @root.to_s))
                .relative_path_from(@root).to_s.tr(File::SEPARATOR, "/")
      end

      def resolution(directive, resolution, paths)
        Parser::LoadDirective.new(
          kind: directive.kind,
          raw_path: directive.raw_path,
          resolution: resolution,
          resolved_paths: paths,
          file_path: directive.file_path,
          line: directive.line
        )
      end
    end
  end
end
