# frozen_string_literal: true

require "package_metrics/errors"
require "package_metrics/parser/file_discovery"

module PackageMetrics
  module Mcp
    # Validates that the supplied analysis paths exist, are directories or `.rb`
    # files, and yield at least one Ruby file before the analysis starts.
    class PathValidator
      RUBY_SUFFIX = ".rb"

      # @param root [String] base for relative paths
      # @param paths [Array<String>] paths supplied by the tool caller
      # @since 0.3.0
      def initialize(root:, paths:)
        @root = root.to_s
        @paths = Array(paths)
      end

      # @return [void]
      # @raise [ConfigurationError] when no path was supplied
      # @raise [PathError] when a path is missing, not Ruby, or yields no Ruby file
      # @since 0.3.0
      def call
        raise ConfigurationError, "paths cannot be empty" if @paths.empty?

        @paths.each { |path| validate_entry!(path) }
        validate_ruby_presence!
      end

      private

      def validate_entry!(path)
        absolute = File.expand_path(path.to_s, @root)
        raise PathError, "path not found: #{path}" unless File.exist?(absolute)
        return if File.directory?(absolute) || ruby_file?(absolute)

        raise PathError, "not a Ruby file: #{path} (expected a directory or .rb file)"
      end

      def ruby_file?(absolute)
        File.file?(absolute) && absolute.end_with?(RUBY_SUFFIX)
      end

      def validate_ruby_presence!
        discovery = Parser::FileDiscovery.new(root: @root, paths: @paths, excludes: [])
        return if discovery.call.any?

        raise PathError, "no Ruby files found in the supplied paths: #{@paths.join(', ')}"
      end
    end
  end
end
