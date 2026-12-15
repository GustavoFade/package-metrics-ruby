# frozen_string_literal: true

require "fileutils"
require "mcp"
require "net/http"
require "open3"
require "rbconfig"
require "socket"
require "tempfile"
require "timeout"
require "uri"

# Helpers for MCP integration specs: real server subprocesses, free ports,
# readiness polling, high-level MCP clients, and temporary projects.
module McpServerHelpers
  ROOT = File.expand_path("../..", __dir__)
  LIB_DIR = File.join(ROOT, "lib")
  EXECUTABLE = File.join(ROOT, "bin", "package-metrics")
  DEFAULT_HOST = "127.0.0.1"
  READY_TIMEOUT = 20
  SHUTDOWN_TIMEOUT = 25

  # A spawned `package-metrics mcp` process whose streams are captured on disk.
  class ServerProcess
    attr_reader :pid, :host, :port, :transport, :working_directory

    def initialize(transport:, args:, working_directory:, host: DEFAULT_HOST, port: nil)
      @transport = transport
      @working_directory = working_directory
      @host = host
      @port = port
      @stdout_file = Tempfile.new("mcp-stdout")
      @stderr_file = Tempfile.new("mcp-stderr")
      @pid = Process.spawn(
        *McpServerHelpers.command(transport, args, host: host, port: port),
        chdir: working_directory,
        out: @stdout_file.path,
        err: @stderr_file.path
      )
    end

    def endpoint
      "http://#{host}:#{port}/mcp"
    end

    def wait_ready
      Timeout.timeout(READY_TIMEOUT) do
        loop do
          break if ready?

          raise "MCP server exited before becoming ready" unless alive?

          sleep 0.05
        end
      end
      self
    end

    def wait(timeout: SHUTDOWN_TIMEOUT)
      return @status if @status

      @status = Timeout.timeout(timeout) { Process.wait2(pid).last }
    rescue Timeout::Error
      Process.kill("KILL", pid)
      @status = Process.wait2(pid).last
      raise
    end

    def stop
      Process.kill("TERM", pid) if alive?
      wait
    end

    def alive?
      return false if @status

      result = Process.waitpid2(pid, Process::WNOHANG)
      @status = result.last if result
      !result
    rescue Errno::ECHILD
      false
    end

    def stdout
      File.read(@stdout_file.path)
    end

    def stderr
      File.read(@stderr_file.path)
    end

    def cleanup
      @stdout_file.close!
      @stderr_file.close!
    end

    private

    def ready?
      return listening? unless transport == :http

      Net::HTTP.get_response(URI("http://#{host}:#{port}/other"))
      true
    rescue StandardError
      false
    end

    def listening?
      Socket.tcp(host, port, connect_timeout: 0.2).close
      true
    rescue SystemCallError, IOError
      false
    end
  end

  def self.command(transport, args, host: DEFAULT_HOST, port: nil)
    command = [RbConfig.ruby, "-I", LIB_DIR, EXECUTABLE, "mcp", "--transport", transport.to_s]
    command += ["--host", host] if transport.to_s == "http" && host != DEFAULT_HOST
    command += ["--port", port.to_s] if transport.to_s == "http" && port
    command + args
  end

  def free_port
    socket = TCPServer.new(DEFAULT_HOST, 0)
    socket.addr[1]
  ensure
    socket&.close
  end

  def spawn_mcp(*args, transport: :http, working_directory: ROOT, host: DEFAULT_HOST, port: nil)
    ServerProcess.new(
      transport: transport, args: args, working_directory: working_directory,
      host: host, port: port
    )
  end

  def start_http_server(**options, &block)
    port = options.delete(:port) || free_port
    server = spawn_mcp(transport: :http, port: port, **options)
    begin
      server.wait_ready
      block ? block.call(server) : server
    ensure
      server.stop if block
    end
  end

  def with_http_server(...)
    start_http_server(...)
  end

  def stdio_client(working_directory: ROOT, args: [])
    transport = MCP::Client::Stdio.new(
      command: RbConfig.ruby,
      args: ["-C", working_directory, "-I", LIB_DIR, EXECUTABLE, "mcp",
             "--transport", "stdio", *args],
      inherit_env: true
    )
    MCP::Client.new(transport: transport)
  end

  def http_client(endpoint)
    MCP::Client.new(transport: MCP::Client::HTTP.new(url: endpoint))
  end

  def spawn_stdio(*args, working_directory: ROOT)
    Open3.popen3(
      RbConfig.ruby, "-C", working_directory, "-I", LIB_DIR, EXECUTABLE, "mcp",
      "--transport", "stdio", *args
    )
  end

  def with_temporary_project(files = {}, &block)
    Dir.mktmpdir("pm-mcp") do |directory|
      files = { "lib/clean.rb" => "module Clean\nend\n" }.merge(files)
      files.each { |path, content| write_project_file(directory, path, content) }
      block.call(directory)
    end
  end

  def write_project_file(directory, path, content)
    full_path = File.join(directory, path)
    FileUtils.mkdir_p(File.dirname(full_path))
    File.write(full_path, content)
  end
end

RSpec.configure do |config|
  config.include McpServerHelpers
end
