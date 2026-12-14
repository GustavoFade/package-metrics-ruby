# frozen_string_literal: true

module PackageMetrics
  module Report
    # A file that was not analyzed and the stable reason why.
    class SkippedFile
      attr_reader :path, :reason, :message

      def initialize(path:, reason:, message:)
        @path = path
        @reason = reason
        @message = message
        freeze
      end
    end
  end
end
