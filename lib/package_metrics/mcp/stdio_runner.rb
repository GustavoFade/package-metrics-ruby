# frozen_string_literal: true

require "mcp"

module PackageMetrics
  module Mcp
    # Serves the SDK server over stdio until end of input, then returns.
    class StdioRunner
      # @param server [MCP::Server]
      # @param transport_factory [#call, nil] overrides the stdio transport
      # @param stderr [IO] diagnostics sink (never stdout)
      # @since 0.3.0
      def initialize(server:, transport_factory: nil, stderr: $stderr)
        @server = server
        @stderr = stderr
        @transport_factory = transport_factory || method(:default_transport)
      end

      # @return [Integer] exit code (zero on EOF)
      # @since 0.3.0
      def call
        @transport_factory.call(@server).open
        0
      end

      private

      def default_transport(server)
        ::MCP::Server::Transports::StdioTransport.new(server)
      end
    end
  end
end
