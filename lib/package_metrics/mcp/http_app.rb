# frozen_string_literal: true

require "rack"

module PackageMetrics
  module Mcp
    # Rack app that serves the Streamable HTTP transport at `/mcp` and returns
    # `404` for every other path.
    class HttpApp
      ENDPOINT_PATH = "/mcp"
      NOT_FOUND_STATUS = 404
      NOT_FOUND_HEADERS = { "content-type" => "text/plain; charset=utf-8" }.freeze
      NOT_FOUND_BODY = ["Not Found\n"].freeze

      # @param transport [#call] the SDK's Streamable HTTP transport
      # @since 0.3.0
      def initialize(transport:)
        @transport = transport
      end

      # @param env [Hash] Rack environment
      # @return [Array] Rack response
      # @since 0.3.0
      def call(env)
        return @transport.call(env) if env["PATH_INFO"] == ENDPOINT_PATH

        [NOT_FOUND_STATUS, NOT_FOUND_HEADERS.dup, NOT_FOUND_BODY]
      end
    end
  end
end
