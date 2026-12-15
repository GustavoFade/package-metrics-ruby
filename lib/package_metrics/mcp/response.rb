# frozen_string_literal: true

require "mcp"

module PackageMetrics
  module Mcp
    # Builds the `MCP::Tool::Response` envelopes used by both tools.
    class Response
      TEXT_CONTENT_TYPE = "text"

      class << self
        # @param structured_content [Hash] the schema-1.0 payload plus `mcp`
        # @param text [String] human-readable summary
        # @return [MCP::Tool::Response]
        # @since 0.3.0
        def analysis(structured_content:, text:)
          ::MCP::Tool::Response.new(
            text_content(text), structured_content: structured_content
          )
        end

        # @return [MCP::Tool::Response] the artifact as text content
        # @since 0.3.0
        def inline_export(format:, media_type:, content:, byte_size:)
          response_with_artifact(
            text: content, format: format, media_type: media_type,
            destination: nil, byte_size: byte_size
          )
        end

        # @return [MCP::Tool::Response] a confirmation plus the destination
        # @since 0.3.0
        def written_export(format:, media_type:, destination:, byte_size:)
          response_with_artifact(
            text: "Wrote #{format} report to #{destination} (#{byte_size} bytes).",
            format: format, media_type: media_type,
            destination: destination, byte_size: byte_size
          )
        end

        # @param code [String] stable error code
        # @param message [String] actionable message
        # @param parameter [String, nil] offending parameter when known
        # @return [MCP::Tool::Response] an `isError` result
        # @since 0.3.0
        def error(code:, message:, parameter: nil)
          ::MCP::Tool::Response.new(
            text_content(message),
            structured_content: { "error" => error_hash(code, message, parameter) },
            error: true
          )
        end

        private

        def response_with_artifact(text:, format:, media_type:, destination:, byte_size:)
          ::MCP::Tool::Response.new(
            text_content(text),
            structured_content: {
              "format" => format.to_s,
              "media_type" => media_type,
              "destination" => destination,
              "byte_size" => byte_size
            }
          )
        end

        def text_content(text)
          [{ type: TEXT_CONTENT_TYPE, text: text }]
        end

        def error_hash(code, message, parameter)
          error = { "code" => code.to_s, "message" => message }
          error["parameter"] = parameter if parameter
          error
        end
      end
    end
  end
end
