# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "rack/mock"
require "socket"
require "stringio"

RSpec.describe PackageMetrics::Mcp::HttpRunner do
  subject(:runner) do
    described_class.new(server: server, settings: settings, stderr: stderr,
                        launcher_factory: launcher_factory)
  end

  let(:server) { PackageMetrics::Mcp::Server.build(working_directory: Dir.pwd) }
  let(:stderr) { StringIO.new }
  let(:port) { free_port }
  let(:settings) do
    PackageMetrics::Mcp::Command::Settings.new(
      transport: :http, host: "127.0.0.1", port: port, working_directory: Dir.pwd
    )
  end
  let(:launcher) { instance_double(Puma::Launcher, run: nil) }
  let(:captured) { {} }
  let(:launcher_factory) do
    lambda do |app:, settings:, log_writer:|
      captured.merge!(app: app, settings: settings, log_writer: log_writer)
      launcher
    end
  end

  describe "#call" do
    it "announces the endpoint on stderr and runs the launcher" do
      expect(runner.call).to eq(0)
      expect(stderr.string).to include(
        "MCP server listening on http://127.0.0.1:#{port}/mcp"
      )
      expect(launcher).to have_received(:run)
    end

    it "serves the protocol app and rejects other paths" do
      runner.call
      env = Rack::MockRequest.env_for("/other")

      expect(captured[:app].call(env).first).to eq(404)
    end

    it "bounds the pool at eight threads and never re-raises SIGTERM" do
      runner.call
      configuration = runner.send(:puma_configuration, app: captured[:app], settings: settings)
      configuration.clamp
      options = configuration.options

      expect(options[:min_threads]).to eq(0)
      expect(options[:max_threads]).to eq(8)
      expect(options[:raise_exception_on_sigterm]).to be(false)
    end

    it "rejects a non-loopback host before binding" do
      settings = instance_double(
        PackageMetrics::Mcp::Command::Settings, host: "0.0.0.0", port: port,
                                                endpoint: "http://0.0.0.0:#{port}/mcp"
      )
      runner = described_class.new(server: server, settings: settings, stderr: stderr,
                                   launcher_factory: launcher_factory)

      expect { runner.call }.to raise_error(PackageMetrics::Error, /loopback/)
      expect(captured).to be_empty
    end

    it "reports an occupied port as a startup error" do
      occupied = TCPServer.new("127.0.0.1", 0)
      busy_port = occupied.addr[1]
      settings = PackageMetrics::Mcp::Command::Settings.new(
        transport: :http, host: "127.0.0.1", port: busy_port, working_directory: Dir.pwd
      )
      runner = described_class.new(server: server, settings: settings, stderr: stderr,
                                   launcher_factory: launcher_factory)

      expect { runner.call }
        .to raise_error(PackageMetrics::Error, /cannot listen on 127\.0\.0\.1:#{busy_port}/)
      expect(captured).to be_empty
    ensure
      occupied&.close
    end
  end
end
