# frozen_string_literal: true

require "puma"
require "puma/configuration"
require "puma/launcher"
require "puma/log_writer"
require "rack/common_logger"
require "socket"

require "package_metrics/errors"

module PackageMetrics
  module Mcp
    # Serves the Streamable HTTP transport through Puma on a loopback address.
    class HttpRunner
      CONCURRENCY_LIMIT = 8

      # @param server [MCP::Server]
      # @param settings [Command::Settings]
      # @param stderr [IO] diagnostics sink; stdout stays untouched
      # @param launcher_factory [#call, nil] overrides the Puma launcher
      # @param transport [#call, nil] overrides the SDK HTTP transport
      # @since 0.3.0
      def initialize(server:, settings:, stderr: $stderr, launcher_factory: nil, transport: nil)
        @server = server
        @settings = settings
        @stderr = stderr
        @transport = transport
        @launcher_factory = launcher_factory || method(:build_launcher)
      end

      # @return [Integer] exit code
      # @raise [PackageMetrics::Error] when the host is not loopback or binding fails
      # @since 0.3.0
      def call
        validate_loopback!
        preflight_bind!
        announce_startup
        run_launcher
      end

      private

      def validate_loopback!
        return if LOOPBACK_HOSTS.include?(@settings.host)

        raise PackageMetrics::Error,
              "host must be a loopback address (127.0.0.1, localhost, or ::1): #{@settings.host}"
      end

      def preflight_bind!
        socket = TCPServer.new(@settings.host, @settings.port)
        socket.close
      rescue SystemCallError => e
        raise PackageMetrics::Error, listen_error_message(e)
      end

      def announce_startup
        @stderr.puts "MCP server listening on #{@settings.endpoint}"
      end

      def run_launcher
        launcher = @launcher_factory.call(app: app, settings: @settings, log_writer: log_writer)
        launcher.run
        0
      rescue Errno::EADDRINUSE, Errno::EACCES, Errno::EADDRNOTAVAIL, SocketError => e
        raise PackageMetrics::Error, listen_error_message(e)
      end

      def listen_error_message(error)
        "cannot listen on #{@settings.host}:#{@settings.port}: #{error.message}"
      end

      def app
        @app ||= Rack::CommonLogger.new(HttpApp.new(transport: transport), @stderr)
      end

      def transport
        @transport ||= ::MCP::Server::Transports::StreamableHTTPTransport.new(
          @server, stateless: true, enable_json_response: true,
                   serve_subscriptions_listen: false
        )
      end

      def log_writer
        Puma::LogWriter.new(@stderr, @stderr)
      end

      def build_launcher(app:, settings:, log_writer:)
        Puma::Launcher.new(puma_configuration(app: app, settings: settings),
                           log_writer: log_writer)
      end

      def puma_configuration(app:, settings:)
        Puma::Configuration.new do |user|
          user.bind "tcp://#{settings.host}:#{settings.port}"
          user.threads 0, CONCURRENCY_LIMIT
          user.app app
          user.environment "production"
          user.raise_exception_on_sigterm false
        end
      end
    end
  end
end
