# frozen_string_literal: true

require "optparse"

require "package_metrics/errors"

module PackageMetrics
  module Mcp
    # `package-metrics mcp` command: parses the transport options, builds the
    # SDK server, and delegates process I/O to the selected runner.
    class Command
      DEFAULT_HOST = "127.0.0.1"
      DEFAULT_PORT = 9393
      DEFAULT_TRANSPORT = :http
      TRANSPORTS = %i[http stdio].freeze
      EXIT_SUCCESS = 0
      EXIT_USAGE = 2

      # Validated server settings shared by the command and the runners.
      class Settings
        attr_reader :transport, :host, :port, :working_directory

        # @param transport [Symbol, String] `:http` or `:stdio`
        # @param host [String] HTTP listen host; must be loopback
        # @param port [Integer] HTTP listen port
        # @param working_directory [String] root for relative paths and config
        # @param host_given [Boolean] whether `--host` was supplied
        # @param port_given [Boolean] whether `--port` was supplied
        # @raise [ConfigurationError] when a setting violates the contract
        # @since 0.3.0
        def initialize(transport:, host:, port:, working_directory:,
                       host_given: false, port_given: false)
          @transport = normalize_transport(transport)
          @host = host.to_s
          @port = port
          @working_directory = working_directory.to_s
          validate!(host_given: host_given, port_given: port_given)
          freeze
        end

        # @return [String] the advertised HTTP endpoint
        # @since 0.3.0
        def endpoint
          "http://#{host}:#{port}/mcp"
        end

        # @return [Boolean] whether the HTTP transport is selected
        # @since 0.3.0
        def http?
          transport == :http
        end

        # @return [Boolean] whether the stdio transport is selected
        # @since 0.3.0
        def stdio?
          transport == :stdio
        end

        private

        def normalize_transport(value)
          candidate = value.to_s.to_sym
          return candidate if TRANSPORTS.include?(candidate)

          raise ConfigurationError, "unsupported transport: #{value}; use http or stdio"
        end

        def validate!(host_given:, port_given:)
          validate_stdio_options!(host_given: host_given, port_given: port_given)
          return unless http?

          validate_host!
          validate_port!
        end

        def validate_stdio_options!(host_given:, port_given:)
          return unless stdio?

          raise ConfigurationError, "--host is only valid with --transport http" if host_given
          raise ConfigurationError, "--port is only valid with --transport http" if port_given
        end

        def validate_host!
          return if LOOPBACK_HOSTS.include?(host)

          raise ConfigurationError,
                "host must be a loopback address (127.0.0.1, localhost, or ::1): #{host}"
        end

        def validate_port!
          return if port.is_a?(Integer) && port.between?(1, 65_535)

          raise ConfigurationError, "port must be between 1 and 65535"
        end
      end

      def self.run(argv, stdout: $stdout, stderr: $stderr, working_directory: Dir.pwd, runners: nil)
        new(stdout: stdout, stderr: stderr, working_directory: working_directory,
            runners: runners).run(argv)
      end

      def initialize(stdout:, stderr:, working_directory: Dir.pwd, runners: nil)
        @stdout = stdout
        @stderr = stderr
        @working_directory = working_directory
        @runners = runners || default_runners
      end

      def run(argv)
        options = parse(argv)
        return print_help if options[:help]

        settings = build_settings(options)
        server = Server.build(working_directory: settings.working_directory, logger: @stderr)
        @runners.fetch(settings.transport).call(settings: settings, server: server, stderr: @stderr)
      rescue OptionParser::ParseError, PackageMetrics::Error => e
        usage_error(e.message)
      end

      private

      def parse(argv)
        options = default_options
        leftovers = build_parser(options).parse(argv)
        raise ConfigurationError, "unexpected arguments: #{leftovers.join(' ')}" if leftovers.any?

        options
      end

      def default_options
        {
          transport: DEFAULT_TRANSPORT,
          host: DEFAULT_HOST,
          port: DEFAULT_PORT,
          host_given: false,
          port_given: false,
          help: false
        }
      end

      def build_parser(options)
        OptionParser.new do |parser|
          parser.banner = "Usage: package-metrics mcp [options]"
          add_transport_options(parser, options)
          parser.on("-h", "--help", "Prints this help") { options[:help] = true }
        end
      end

      def add_transport_options(parser, options)
        parser.on("--transport NAME", "http (default) or stdio") do |value|
          options[:transport] = value
        end
        parser.on("--host HOST", "Loopback HTTP host (default 127.0.0.1)") do |value|
          options[:host] = value
          options[:host_given] = true
        end
        parser.on("--port PORT", Integer, "HTTP port (default 9393)") do |value|
          options[:port] = value
          options[:port_given] = true
        end
      end

      def build_settings(options)
        Settings.new(
          transport: options[:transport], host: options[:host], port: options[:port],
          working_directory: @working_directory,
          host_given: options[:host_given], port_given: options[:port_given]
        )
      end

      def default_runners
        {
          http: lambda do |settings:, server:, stderr:|
            HttpRunner.new(server: server, settings: settings, stderr: stderr).call
          end,
          stdio: lambda do |_settings:, server:, stderr:|
            StdioRunner.new(server: server, stderr: stderr).call
          end
        }
      end

      def print_help
        @stdout.puts usage_text
        EXIT_SUCCESS
      end

      def usage_text
        <<~HELP
          Usage: package-metrics mcp [--transport http|stdio] [--host HOST] [--port PORT]
                                     [-h|--help]

          Options:
            --transport NAME             http (default) or stdio
            --host HOST                  Loopback HTTP host: 127.0.0.1, localhost, or ::1
            --port PORT                  HTTP port between 1 and 65535 (default 9393)
            -h, --help                   Prints this help
        HELP
      end

      def usage_error(message)
        @stderr.puts message
        EXIT_USAGE
      end
    end
  end
end
