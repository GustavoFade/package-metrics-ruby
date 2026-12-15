# frozen_string_literal: true

require "fileutils"
require "securerandom"

require "package_metrics/errors"

module PackageMetrics
  module Mcp
    # Writes an export artifact atomically: a uniquely named temporary file in
    # the destination directory, then a rename over the destination.
    #
    # Only atomic replacement and last-write-wins are guaranteed; permission
    # bits, ownership, and symbolic-link behavior are outside the contract.
    class DestinationWriter
      # Raised when the destination cannot be created, written, or renamed.
      class WriteError < PackageMetrics::Error; end

      TEMP_SUFFIX = ".tmp"
      FILE_MODE = 0o644
      EXCLUSIVE_FLAGS = File::WRONLY | File::CREAT | File::EXCL

      # @param destination [String] file to replace
      # @since 0.3.0
      def initialize(destination:)
        @destination = destination.to_s
      end

      # @param content [String] complete artifact
      # @return [Integer] the artifact's byte size
      # @raise [WriteError] when any filesystem step fails
      # @since 0.3.0
      def call(content)
        absolute = File.expand_path(@destination)
        FileUtils.mkdir_p(File.dirname(absolute))
        temporary = temporary_path(absolute)
        write_and_rename(temporary, absolute, content)
        content.bytesize
      rescue SystemCallError => e
        remove_temporary(temporary)
        raise WriteError, "cannot write #{@destination}: #{e.message}"
      end

      private

      def write_and_rename(temporary, destination, content)
        File.open(temporary, EXCLUSIVE_FLAGS, FILE_MODE) do |file|
          file.write(content)
          file.flush
        end
        File.rename(temporary, destination)
      end

      def temporary_path(destination)
        File.join(
          File.dirname(destination),
          ".#{File.basename(destination)}.#{Process.pid}.#{SecureRandom.hex(6)}#{TEMP_SUFFIX}"
        )
      end

      def remove_temporary(temporary)
        File.delete(temporary) if temporary && File.exist?(temporary)
      rescue SystemCallError
        nil
      end
    end
  end
end
