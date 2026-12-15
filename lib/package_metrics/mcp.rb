# frozen_string_literal: true

require "mcp"

module PackageMetrics
  # Local MCP server adapter exposing the analysis pipeline to AI agents over
  # Streamable HTTP and stdio. Loaded lazily by the CLI only for the `mcp`
  # subcommand so ordinary analyses do not load the SDK, Rack, or Puma.
  module Mcp
  end
end
