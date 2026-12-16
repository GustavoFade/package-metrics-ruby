# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "stringio"

RSpec.describe PackageMetrics::Mcp::StdioRunner do
  subject(:runner) do
    described_class.new(server: server, transport_factory: transport_factory, stderr: stderr)
  end

  let(:server) { instance_double(MCP::Server) }
  let(:stderr) { StringIO.new }
  let(:transport) { instance_double(MCP::Server::Transports::StdioTransport, open: nil) }
  let(:transport_factory) { ->(_server) { transport } }

  describe "#call" do
    it "opens the stdio transport on the supplied server" do
      allow(transport_factory).to receive(:call).with(server).and_return(transport)
      expect(runner.call).to eq(0)
      expect(transport_factory).to have_received(:call).with(server)
      expect(transport).to have_received(:open)
    end

    it "returns zero when the transport reaches end of input" do
      expect(runner.call).to eq(0)
    end

    it "keeps diagnostics off stdout" do
      expect(runner.call).to eq(0)
      expect(stderr.string).to be_empty
    end

    it "uses the SDK stdio transport by default" do
      transport = instance_double(MCP::Server::Transports::StdioTransport, open: nil)
      allow(MCP::Server::Transports::StdioTransport).to receive(:new).and_return(transport)
      default_runner = described_class.new(server: server)

      expect(default_runner.call).to eq(0)
      expect(transport).to have_received(:open)
    end
  end
end
