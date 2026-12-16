# frozen_string_literal: true

require "mcp"

require "package_metrics/mcp/service"

module PackageMetrics
  module Mcp
    module Tools
      # `export_report` tool: renders the analysis as a summary, JSON, CSV, or
      # self-contained HTML artifact, inline or written atomically.
      class Export < ::MCP::Tool
        DESCRIPTION = <<~TEXT
          Analyzes the same paths and renders the result as a terminal summary,
          JSON, CSV, or self-contained HTML report. Omit output to receive the
          artifact inline; provide output to write it atomically to that
          destination and receive the path and byte size. HTML honors
          report_title and the configuration file's report.title.
        TEXT

        INPUT_SCHEMA = {
          type: "object",
          properties: {
            paths: {
              type: "array",
              description: "Same semantics as analyze_project.",
              items: { type: "string", minLength: 1 },
              minItems: 1
            },
            format: {
              type: "string",
              description: "Artifact format.",
              enum: %w[summary json csv html]
            },
            grouping: {
              type: "string",
              enum: %w[namespace file class],
              default: "namespace"
            },
            exclude: {
              type: "array",
              items: { type: "string", minLength: 1 }
            },
            config: { type: "string", minLength: 1 },
            threshold_distance: { type: "number", minimum: 0, maximum: 1 },
            threshold_afferent: { type: "integer", minimum: 0 },
            threshold_efferent: { type: "integer", minimum: 0 },
            fail_above_distance: { type: "number", minimum: 0, maximum: 1 },
            output: {
              type: "string",
              description: "Destination file. Omit (or pass '-') to return the " \
                           "artifact inline instead of writing a file.",
              minLength: 1
            },
            report_title: {
              type: "string",
              description: "HTML report title. Overrides report.title from the " \
                           "configuration file; ignored by other formats. Empty " \
                           "or blank is an error.",
              minLength: 1
            }
          },
          required: %w[paths format],
          additionalProperties: false
        }.freeze

        tool_name "export_report"
        title "Export report"
        description DESCRIPTION
        input_schema INPUT_SCHEMA

        # @param paths [Array<String>] Ruby paths to analyze
        # @param format [String] one of summary, json, csv, html
        # @param server_context [MCP::ServerContext] carries the working directory
        # @param options [Hash] the remaining analysis and export settings
        # @return [MCP::Tool::Response]
        # @since 0.3.0
        def self.call(paths:, format:, server_context:, **options)
          service = Service.new(
            working_directory: server_context.working_directory,
            logger: server_context.logger
          )
          service.export(options.merge(paths: paths, format: format))
        end
      end
    end
  end
end
