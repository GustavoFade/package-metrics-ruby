# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "stringio"

RSpec.describe PackageMetrics::Mcp::Command do
  subject(:run_command) do
    described_class.run(argv, stdout: stdout, stderr: stderr, working_directory: working_directory,
                              runners: runners)
  end

  let(:stdout) { StringIO.new }
  let(:stderr) { StringIO.new }
  let(:working_directory) { Dir.pwd }
  let(:captured) { {} }
  let(:successful_runner) do
    lambda do |settings:, server:, stderr:|
      captured.merge!(settings: settings, server: server, stderr: stderr)
      0
    end
  end
  let(:runners) { { http: successful_runner, stdio: successful_runner } }

  describe "defaults" do
    let(:argv) { [] }

    it "starts the HTTP transport on loopback port 9393" do
      expect(run_command).to eq(0)
      expect(captured[:settings].transport).to eq(:http)
      expect(captured[:settings].host).to eq("127.0.0.1")
      expect(captured[:settings].port).to eq(9393)
      expect(captured[:settings].endpoint).to eq("http://127.0.0.1:9393/mcp")
    end

    it "builds a server with the working directory context" do
      run_command

      expect(captured[:server]).to be_a(MCP::Server)
      expect(captured[:server].name).to eq("package-metrics")
    end
  end

  describe "transport selection" do
    it "routes stdio settings to the stdio runner" do
      expect(described_class.run(["--transport", "stdio"], stdout: stdout, stderr: stderr,
                                                           runners: runners)).to eq(0)
      expect(captured[:settings].transport).to eq(:stdio)
    end

    it "accepts localhost as a loopback host" do
      expect(described_class.run(["--host", "localhost", "--port", "9500"],
                                 stdout: stdout, stderr: stderr, runners: runners)).to eq(0)
      expect(captured[:settings].host).to eq("localhost")
      expect(captured[:settings].port).to eq(9500)
    end

    it "accepts the IPv6 loopback host" do
      expect(described_class.run(["--host", "::1"], stdout: stdout, stderr: stderr,
                                                    runners: runners)).to eq(0)
      expect(captured[:settings].host).to eq("::1")
    end
  end

  describe "usage errors" do
    it "rejects a non-loopback host without starting a runner" do
      code = described_class.run(["--host", "0.0.0.0"], stdout: stdout, stderr: stderr,
                                                        runners: runners)

      expect(code).to eq(2)
      expect(stderr.string).to include("loopback")
      expect(captured).to be_empty
    end

    it "rejects an invalid transport" do
      expect(described_class.run(["--transport", "tcp"], stdout: stdout, stderr: stderr,
                                                         runners: runners)).to eq(2)
      expect(stderr.string).to include("unsupported transport")
    end

    it "rejects a non-numeric port" do
      expect(described_class.run(["--port", "abc"], stdout: stdout, stderr: stderr,
                                                    runners: runners)).to eq(2)
      expect(stderr.string).to include("port")
    end

    it "rejects a port outside 1..65535" do
      expect(described_class.run(["--port", "70000"], stdout: stdout, stderr: stderr,
                                                      runners: runners)).to eq(2)
      expect(stderr.string).to include("between 1 and 65535")
    end

    it "rejects --host with stdio" do
      code = described_class.run(["--transport", "stdio", "--host", "localhost"],
                                 stdout: stdout, stderr: stderr, runners: runners)

      expect(code).to eq(2)
      expect(stderr.string).to include("--host")
    end

    it "rejects --port with stdio" do
      code = described_class.run(["--transport", "stdio", "--port", "9500"],
                                 stdout: stdout, stderr: stderr, runners: runners)

      expect(code).to eq(2)
      expect(stderr.string).to include("--port")
    end

    it "rejects unknown options" do
      expect(described_class.run(["--bogus"], stdout: stdout, stderr: stderr,
                                              runners: runners)).to eq(2)
      expect(stderr.string).to include("invalid option")
      expect(stderr.string).not_to include("from ")
    end

    it "rejects extra positional arguments" do
      expect(described_class.run(["extra"], stdout: stdout, stderr: stderr,
                                            runners: runners)).to eq(2)
      expect(stderr.string).to include("unexpected arguments")
    end

    it "reports runner startup failures without a stack trace" do
      failing = ->(**) { raise PackageMetrics::Error, "cannot listen on 127.0.0.1:9393" }
      code = described_class.run([], stdout: stdout, stderr: stderr,
                                     runners: { http: failing, stdio: failing })

      expect(code).to eq(2)
      expect(stderr.string).to include("cannot listen on")
      expect(stderr.string).not_to include("from ")
    end
  end

  describe "default runners" do
    it "dispatches HTTP settings to the real HTTP runner" do
      http_runner = instance_double(PackageMetrics::Mcp::HttpRunner, call: 0)
      allow(PackageMetrics::Mcp::HttpRunner).to receive(:new).and_return(http_runner)

      expect(described_class.run([], stdout: stdout, stderr: stderr)).to eq(0)
      expect(http_runner).to have_received(:call)
    end

    it "dispatches stdio settings to the real stdio runner" do
      stdio_runner = instance_double(PackageMetrics::Mcp::StdioRunner, call: 0)
      allow(PackageMetrics::Mcp::StdioRunner).to receive(:new).and_return(stdio_runner)

      code = described_class.run(["--transport", "stdio"], stdout: stdout, stderr: stderr)

      expect(code).to eq(0)
      expect(stdio_runner).to have_received(:call)
    end
  end

  describe "--help" do
    it "prints the command usage on stdout and exits zero" do
      expect(described_class.run(["--help"], stdout: stdout, stderr: stderr,
                                             runners: runners)).to eq(0)
      expect(stdout.string).to include("Usage: package-metrics mcp")
      expect(stdout.string).to include("--transport")
      expect(stderr.string).to be_empty
    end
  end
end
