# frozen_string_literal: true

module PackageMetrics
  module Parser
    # A constant reference found in the analyzed source code.
    class Reference
      attr_reader :raw_name, :absolute, :lexical_nesting, :source_namespace, :file_path, :line

      def initialize(raw_name:, absolute:, lexical_nesting:, source_namespace:, file_path:, line:)
        @raw_name = raw_name.to_s.freeze
        @absolute = absolute
        @lexical_nesting = lexical_nesting.map(&:to_s).freeze
        @source_namespace = source_namespace
        @file_path = file_path
        @line = line
        freeze
      end

      def absolute?
        @absolute
      end
    end
  end
end
