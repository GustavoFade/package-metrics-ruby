# frozen_string_literal: true

require "mcp"

require "package_metrics"

module PackageMetrics
  # Local MCP server adapter exposing the analysis pipeline to AI agents over
  # Streamable HTTP and stdio. Loaded lazily by the CLI only for the `mcp`
  # subcommand so ordinary analyses do not load the SDK, Rack, or Puma.
  module Mcp
    # Hosts accepted by the HTTP transport; the server never binds elsewhere.
    LOOPBACK_HOSTS = %w[127.0.0.1 localhost ::1].freeze
  end
end

require "package_metrics/mcp/command"
require "package_metrics/mcp/path_validator"
require "package_metrics/mcp/request"
require "package_metrics/mcp/response"
require "package_metrics/mcp/gate"
require "package_metrics/mcp/text_report"
require "package_metrics/mcp/destination_writer"
require "package_metrics/mcp/service"
require "package_metrics/mcp/tools/analysis"
require "package_metrics/mcp/tools/export"
require "package_metrics/mcp/server"
require "package_metrics/mcp/stdio_runner"
require "package_metrics/mcp/http_app"
require "package_metrics/mcp/http_runner"
