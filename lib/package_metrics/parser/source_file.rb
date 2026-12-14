# frozen_string_literal: true

module PackageMetrics
  module Parser
    # A Ruby file discovered for analysis. Reading it happens at most once and
    # records a stable skip reason instead of raising for invalid files.
    class SourceFile
      READ_ERROR_MESSAGES = {
        Errno::ENOENT => "file not found",
        Errno::EACCES => "permission denied",
        Errno::EISDIR => "is a directory"
      }.freeze
      FALLBACK_READ_ERROR = "unreadable file"
      INVALID_ENCODING_MESSAGE = "invalid UTF-8 encoding"

      attr_reader :absolute_path, :relative_path, :status, :skip_reason, :error_message

      def initialize(absolute_path:, relative_path:)
        @absolute_path = absolute_path
        @relative_path = relative_path
        @status = :pending
        @skip_reason = nil
        @error_message = nil
      end

      # Returns the UTF-8 content, or nil when the file cannot be read.
      def read
        content = File.read(@absolute_path, mode: "rb").force_encoding(Encoding::UTF_8)

        unless content.valid_encoding?
          mark_skipped(:encoding_error, INVALID_ENCODING_MESSAGE)
          return nil
        end

        @status = :analyzed
        content
      rescue SystemCallError, IOError => e
        mark_skipped(:read_error, read_error_message(e))
        nil
      end

      def mark_skipped(reason, message)
        @status = :skipped
        @skip_reason = reason
        @error_message = message
      end

      def skipped?
        @status == :skipped
      end

      private

      def read_error_message(error)
        self.class::READ_ERROR_MESSAGES.fetch(error.class, self.class::FALLBACK_READ_ERROR)
      end
    end
  end
end
