# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "rack/mock"

RSpec.describe PackageMetrics::Mcp::HttpApp do
  subject(:app) { described_class.new(transport: transport) }

  let(:transport) do
    instance_double(MCP::Server::Transports::StreamableHTTPTransport)
  end
  let(:protocol_response) { [200, { "content-type" => "application/json" }, ["{}"]] }

  def request(path, method: "POST")
    Rack::MockRequest.env_for(path, method: method)
  end

  describe "#call" do
    it "delegates /mcp to the streamable HTTP transport" do
      allow(transport).to receive(:call).and_return(protocol_response)
      env = request("/mcp")

      expect(app.call(env)).to eq(protocol_response)
      expect(transport).to have_received(:call).with(env)
    end

    it "returns 404 for other paths" do
      status, headers, body = app.call(request("/other"))

      expect(status).to eq(404)
      expect(headers["content-type"]).to include("text/plain")
      expect(body).to eq(["Not Found\n"])
    end

    it "does not delegate /mcp sub-paths" do
      allow(transport).to receive(:call)

      expect(app.call(request("/mcp/extra")).first).to eq(404)
      expect(transport).not_to have_received(:call)
    end

    it "passes other HTTP methods on /mcp through unchanged" do
      allow(transport).to receive(:call).and_return([405, {}, ["Method Not Allowed"]])

      expect(app.call(request("/mcp", method: "GET")).first).to eq(405)
    end
  end
end
