# frozen_string_literal: true

require "pathname"

require "package_metrics/parser/source_file"

module PackageMetrics
  module Parser
    # Discovers the Ruby files under the configured paths, applies exclusions,
    # deduplicates overlapping paths, and returns them in a stable order.
    class FileDiscovery
      FILE_GLOB = "**/*.rb"
      RUBY_SUFFIX = ".rb"
      FNMATCH_FLAGS = File::FNM_PATHNAME | File::FNM_EXTGLOB

      def initialize(root:, paths:, excludes: [])
        @root = Pathname.new(File.expand_path(root.to_s))
        @paths = Array(paths)
        @excludes = Array(excludes).map(&:to_s)
      end

      def call
        files = absolute_paths.uniq.map { |absolute| source_file(absolute) }

        files.reject { |file| excluded?(file.relative_path) }.sort_by(&:relative_path)
      end

      private

      def source_file(absolute)
        SourceFile.new(absolute_path: absolute, relative_path: relative(absolute))
      end

      def absolute_paths
        @paths.flat_map { |path| discover(path) }
      end

      def discover(path)
        absolute = File.expand_path(path.to_s, @root.to_s)

        if File.directory?(absolute)
          ruby_files_under(absolute)
        elsif File.file?(absolute) && absolute.end_with?(RUBY_SUFFIX)
          [absolute]
        else
          []
        end
      end

      def ruby_files_under(directory)
        Dir.glob(File.join(directory, FILE_GLOB)).select { |file| File.file?(file) }
      end

      def relative(absolute)
        Pathname.new(absolute).relative_path_from(@root).to_s.tr(File::SEPARATOR, "/")
      end

      def excluded?(relative_path)
        @excludes.any? do |pattern|
          File.fnmatch?(pattern, relative_path, FNMATCH_FLAGS)
        end
      end
    end
  end
end
