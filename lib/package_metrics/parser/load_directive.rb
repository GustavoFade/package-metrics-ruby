# frozen_string_literal: true

module PackageMetrics
  module Parser
    # A `require`, `require_relative`, or `require_all` call found in the source.
    class LoadDirective
      KINDS = %i[require require_relative require_all].freeze
      RESOLUTIONS = %i[exact suffix directory unresolved dynamic].freeze

      attr_reader :kind, :raw_path, :resolution, :resolved_paths, :file_path, :line

      def initialize(
        kind:, raw_path:, file_path:, line:,
        resolution: :unresolved, resolved_paths: []
      )
        validate!(kind, resolution)

        @kind = kind
        @raw_path = raw_path
        @resolution = resolution
        @resolved_paths = resolved_paths.map(&:to_s).freeze
        @file_path = file_path
        @line = line
        freeze
      end

      private

      def validate!(kind, resolution)
        raise ArgumentError, "unknown load kind: #{kind.inspect}" unless KINDS.include?(kind)
        return if RESOLUTIONS.include?(resolution)

        raise ArgumentError, "unknown load resolution: #{resolution.inspect}"
      end
    end
  end
end
