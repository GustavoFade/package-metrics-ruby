# frozen_string_literal: true

require "mcp"

require "package_metrics/mcp/service"

module PackageMetrics
  module Mcp
    module Tools
      # `analyze_project` tool: the full structured metrics payload plus a
      # human-readable summary.
      class Analysis < ::MCP::Tool
        DESCRIPTION = <<~TEXT
          Runs PackageMetrics' static architecture analysis on one or more Ruby
          paths and returns the complete metrics payload plus a human-readable
          summary. The analyzed code is never executed. Every path must exist
          and be a directory or a .rb file, and at least one supplied path must
          contain a Ruby file. Paths are resolved from the server's working
          directory.
        TEXT

        INPUT_SCHEMA = {
          type: "object",
          properties: {
            paths: {
              type: "array",
              description: "Ruby paths to analyze: directories or .rb files, relative " \
                           "to the server's working directory or absolute. Required " \
                           "and must not be empty.",
              items: { type: "string", minLength: 1 },
              minItems: 1
            },
            grouping: {
              type: "string",
              description: "Metric aggregation level. Defaults to the configuration " \
                           "file value or 'namespace'.",
              enum: %w[namespace file class],
              default: "namespace"
            },
            exclude: {
              type: "array",
              description: "Additional exclusion globs applied to relative paths. " \
                           "Added to the configuration file's exclusions.",
              items: { type: "string", minLength: 1 }
            },
            config: {
              type: "string",
              description: "Configuration file path. When omitted, " \
                           ".package_metrics.yml in the server's working directory " \
                           "is used if present.",
              minLength: 1
            },
            threshold_distance: {
              type: "number",
              description: "Informational distance threshold; does not enable the gate.",
              minimum: 0,
              maximum: 1
            },
            threshold_afferent: {
              type: "integer",
              description: "Informational Ca threshold; does not change success or failure.",
              minimum: 0
            },
            threshold_efferent: {
              type: "integer",
              description: "Informational Ce threshold; does not change success or failure.",
              minimum: 0
            },
            fail_above_distance: {
              type: "number",
              description: "Distance gate: the result reports a violation when any " \
                           "package has D greater than this value. Also sets the " \
                           "distance threshold, matching the CLI.",
              minimum: 0,
              maximum: 1
            }
          },
          required: ["paths"],
          additionalProperties: false
        }.freeze

        tool_name "analyze_project"
        title "Analyze project"
        description DESCRIPTION
        input_schema INPUT_SCHEMA

        # @param paths [Array<String>] Ruby paths to analyze
        # @param server_context [MCP::ServerContext] carries the working directory
        # @param options [Hash] the remaining analysis settings
        # @return [MCP::Tool::Response]
        # @since 0.3.0
        def self.call(paths:, server_context:, **options)
          service = Service.new(
            working_directory: server_context.working_directory,
            logger: server_context.logger
          )
          service.analyze(options.merge(paths: paths))
        end
      end
    end
  end
end
