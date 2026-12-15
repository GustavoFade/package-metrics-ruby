# frozen_string_literal: true

require "package_metrics"
require "package_metrics/report/payload"
require "package_metrics/report/csv_exporter"
require "package_metrics/report/html_exporter"
require "package_metrics/report/json_exporter"
require "package_metrics/report/summary"

require "package_metrics/mcp/destination_writer"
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
        [PackageMetrics::ConfigurationError, "invalid_request"],
        [DestinationWriter::WriteError, "write_error"]
      ].freeze
      MEDIA_TYPES = {
        "summary" => "text/plain",
        "json" => "application/json",
        "csv" => "text/csv",
        "html" => "text/html"
      }.freeze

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
        perform("analyze_project") do
          request = build_request(arguments, mode: :analysis)
          analysis_response(request, run_analysis(request))
        end
      end

      # @param arguments [Hash] `export_report` arguments
      # @return [MCP::Tool::Response]
      # @since 0.3.0
      def export(arguments)
        perform("export_report") do
          request = build_request(arguments, mode: :export)
          artifact = render(request, run_analysis(request))
          write_or_inline(request, artifact)
        end
      end

      private

      def perform(tool_name)
        response = yield
        log_outcome(tool_name, response)
        response
      rescue PackageMetrics::Error => e
        fail_tool(tool_name, error_response(e))
      rescue StandardError => e
        fail_tool(tool_name, unexpected_response(e))
      end

      def fail_tool(tool_name, response)
        log_outcome(tool_name, response)
        response
      end

      def log_outcome(tool_name, response)
        code = response.structured_content.is_a?(Hash) &&
               response.structured_content.dig("error", "code")
        outcome = response.error? ? "error" : "ok"
        suffix = code ? " code=#{code}" : ""
        @logger.puts("tool=#{tool_name} outcome=#{outcome}#{suffix}")
      end

      def build_request(arguments, mode:)
        request = Request.from(arguments, working_directory: @working_directory, mode: mode)
        PathValidator.new(root: @working_directory, paths: request.paths).call
        request
      end

      def run_analysis(request)
        PackageMetrics.analyze(
          request.paths, root: @working_directory, config: request.configuration
        )
      end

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

      def render(request, result)
        case request.format
        when :json then Report::JsonExporter.call(result)
        when :csv then Report::CsvExporter.call(result)
        when :html then Report::HtmlExporter.call(result, title: request.report_title)
        else Report::Summary.call(result)
        end
      end

      def write_or_inline(request, artifact)
        format = request.format
        media_type = MEDIA_TYPES.fetch(format.to_s)
        return inline_response(format, media_type, artifact) if request.inline_output?

        written_response(request, media_type, artifact)
      end

      def inline_response(format, media_type, artifact)
        Response.inline_export(
          format: format, media_type: media_type,
          content: artifact, byte_size: artifact.bytesize
        )
      end

      def written_response(request, media_type, artifact)
        destination = File.expand_path(request.output, @working_directory)
        byte_size = DestinationWriter.new(destination: destination).call(artifact)
        Response.written_export(
          format: request.format, media_type: media_type,
          destination: request.output, byte_size: byte_size
        )
      end

      def error_response(error)
        code = error_code(error)
        message = code.nil? ? INTERNAL_ERROR_MESSAGE : error.message
        report_unexpected(error) if code.nil?
        Response.error(code: code || "internal_error", message: message,
                       parameter: error_parameter(error))
      end

      def error_code(error)
        match = ERROR_CODES.find { |klass, _| error.is_a?(klass) }
        match&.last
      end

      def error_parameter(error)
        error.parameter if error.respond_to?(:parameter)
      end

      def unexpected_response(error)
        report_unexpected(error)
        Response.error(code: "internal_error", message: INTERNAL_ERROR_MESSAGE)
      end

      def report_unexpected(error)
        @logger.puts "#{error.class}: #{error.message}"
        @logger.puts error.backtrace.first if error.backtrace&.any?
      end
    end
  end
end
