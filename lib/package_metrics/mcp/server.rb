# frozen_string_literal: true

require "mcp"

require "package_metrics/version"

module PackageMetrics
  module Mcp
    # Builds the SDK server with the product identity and the registered tools.
    class Server
      NAME = "package-metrics"
      TITLE = "PackageMetrics"
      INSTRUCTIONS = <<~TEXT
        PackageMetrics measures static architecture metrics (Ca, Ce, A, I, D)
        for Ruby projects without executing their code.

        Use analyze_project to obtain the structured metrics and a terminal
        summary for one or more Ruby paths. Use export_report to obtain or
        write a summary, JSON, CSV, or self-contained HTML artifact. Paths are
        resolved from the server's working directory.
      TEXT

      # Per-request context made available to tool handlers through the SDK's
      # `server_context` delegation.
      Context = Struct.new(:working_directory, :logger, keyword_init: true)

      # @param working_directory [String] root for relative paths and config
      # @param logger [IO] diagnostics sink (stderr)
      # @param tools [Array<Class>, nil] `MCP::Tool` subclasses to register
      # @return [MCP::Server]
      # @since 0.3.0
      def self.build(working_directory:, logger: $stderr, tools: nil)
        ::MCP::Server.new(
          name: NAME,
          title: TITLE,
          version: PackageMetrics::VERSION,
          instructions: INSTRUCTIONS,
          server_context: Context.new(working_directory: working_directory, logger: logger),
          configuration: configuration_for(logger),
          tools: tools || default_tools
        )
      end

      def self.configuration_for(logger)
        ::MCP::Configuration.new(
          exception_reporter: lambda do |exception, context|
            logger.puts("mcp error: #{exception.class}: #{exception.message}")
            logger.puts(context.inspect) if context && !context.empty?
          end
        )
      end
      private_class_method :configuration_for

      def self.default_tools
        [Tools::Analysis, Tools::Export]
      end
      private_class_method :default_tools
    end
  end
end
