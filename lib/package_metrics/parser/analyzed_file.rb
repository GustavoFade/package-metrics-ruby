# frozen_string_literal: true

module PackageMetrics
  module Parser
    # Compact record of a parsed file. It replaces the AST after extraction so
    # the analysis does not retain file contents or syntax trees.
    class AnalyzedFile
      attr_reader :relative_path, :types, :methods, :references, :load_directives,
                  :skip_reason, :error_message

      def initialize(
        relative_path:, types: [], methods: [], references: [], load_directives: [],
        skip_reason: nil, error_message: nil
      )
        @relative_path = relative_path
        @types = types.freeze
        @methods = methods.freeze
        @references = references.freeze
        @load_directives = load_directives.freeze
        @skip_reason = skip_reason
        @error_message = error_message
        freeze
      end

      def skipped?
        !@skip_reason.nil?
      end
    end
  end
end
