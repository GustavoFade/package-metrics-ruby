# frozen_string_literal: true

require "package_metrics"
require "package_metrics/report/payload"

require "package_metrics/mcp/gate"
require "package_metrics/mcp/path_validator"
require "package_metrics/mcp/request"
require "package_metrics/mcp/response"
require "package_metrics/mcp/text_report"

module PackageMetrics
  module Mcp
    # Orchestrates tool calls: builds the request, validates paths, runs the
    # analysis, and maps failures to typed tool responses.
    class Service
      INTERNAL_ERROR_MESSAGE = "unexpected error while analyzing the project"
      ERROR_CODES = [
        [PackageMetrics::PathError, "invalid_path"],
        [PackageMetrics::ConfigurationError, "invalid_request"]
      ].freeze

      # @param working_directory [String] root for relative paths and config
      # @param logger [IO] diagnostics sink (stderr)
      # @since 0.3.0
      def initialize(working_directory: Dir.pwd, logger: $stderr)
        @working_directory = working_directory.to_s
        @logger = logger
      end

      # @param arguments [Hash] `analyze_project` arguments
      # @return [MCP::Tool::Response]
      # @since 0.3.0
      def analyze(arguments)
        request = Request.from(arguments, working_directory: @working_directory, mode: :analysis)
        PathValidator.new(root: @working_directory, paths: request.paths).call
        result = PackageMetrics.analyze(
          request.paths, root: @working_directory, config: request.configuration
        )
        analysis_response(request, result)
      rescue PackageMetrics::Error => e
        error_response(e)
      rescue StandardError => e
        report_unexpected(e)
        Response.error(code: "internal_error", message: INTERNAL_ERROR_MESSAGE)
      end

      private

      def analysis_response(request, result)
        gate = Gate.new(result: result,
                        fail_above_distance: request.configuration.fail_above_distance)
        Response.analysis(
          structured_content: envelope(request, result, gate),
          text: TextReport.call(result, warnings: request.configuration.warnings, gate: gate)
        )
      end

      def envelope(request, result, gate)
        Report::Payload.call(result).merge(
          "mcp" => {
            "warnings" => request.configuration.warnings.to_a,
            "gate" => gate.to_h
          }
        )
      end

      def error_response(error)
        Response.error(code: error_code(error), message: error.message,
                       parameter: error_parameter(error))
      end

      def error_code(error)
        match = ERROR_CODES.find { |klass, _| error.is_a?(klass) }
        match ? match.last : "internal_error"
      end

      def error_parameter(error)
        error.parameter if error.respond_to?(:parameter)
      end

      def report_unexpected(error)
        @logger.puts "#{error.class}: #{error.message}"
        @logger.puts error.backtrace.first if error.backtrace&.any?
      end
    end
  end
end
