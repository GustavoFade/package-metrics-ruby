# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "json"
require "net/http"
require "socket"
require "uri"

RSpec.describe "MCP HTTP security" do
  let(:working_directory) { project_fixture("clean_layers").to_s }

  def post(server, body, headers: {})
    uri = URI(server.endpoint)
    Net::HTTP.start(uri.host, uri.port) do |http|
      request = Net::HTTP::Post.new(
        uri.request_uri,
        { "Content-Type" => "application/json",
          "Accept" => "application/json, text/event-stream" }.merge(headers)
      )
      request.body = body
      http.request(request)
    end
  end

  def tools_list(id = 1)
    JSON.generate(jsonrpc: "2.0", id: id, method: "tools/list")
  end

  describe "startup validation" do
    it "refuses a non-loopback host with exit 2 and no stack trace" do
      server = spawn_mcp("--host", "0.0.0.0")
      status = server.wait

      expect(status.exitstatus).to eq(2)
      expect(server.stderr).to include("loopback")
      expect(server.stderr).not_to include("from ")
    ensure
      server&.cleanup
    end

    it "exits 2 when the port is already in use" do
      occupied = TCPServer.new("127.0.0.1", 0)
      server = spawn_mcp(transport: :http, port: occupied.addr[1])
      status = server.wait

      expect(status.exitstatus).to eq(2)
      expect(server.stderr).to include("cannot listen on")
    ensure
      occupied&.close
      server&.cleanup
    end

    it "rejects invalid transports, ports, and stdio address options" do
      cases = [
        ["--transport", "tcp"],
        ["--port", "abc"],
        ["--port", "70000"],
        ["--transport", "stdio", "--host", "localhost"],
        ["--transport", "stdio", "--port", "9500"]
      ]

      cases.each do |arguments|
        server = spawn_mcp(*arguments)
        expect(server.wait.exitstatus).to eq(2)
        expect(server.stderr).not_to include("from ")
        server.cleanup
      end
    end
  end

  describe "request validation" do
    it "accepts requests without Origin and refuses unexpected browser origins" do
      with_http_server(working_directory: working_directory) do |server|
        accepted = post(server, tools_list)
        refused = post(server, tools_list, headers: { "Origin" => "https://evil.example" })

        expect(accepted.code).to eq("200")
        expect(refused.code).to eq("403")
      end
    end

    it "refuses a non-loopback Host header" do
      with_http_server(working_directory: working_directory) do |server|
        response = post(server, tools_list, headers: { "Host" => "evil.example" })

        expect(response.code).to eq("403")
      end
    end

    it "returns 404 outside /mcp" do
      with_http_server(working_directory: working_directory) do |server|
        uri = URI(server.endpoint)
        response = Net::HTTP.get_response(URI("http://#{uri.host}:#{uri.port}/other"))

        expect(response.code).to eq("404")
        expect(response.body).to include("Not Found")
      end
    end

    it "survives 100 consecutive invalid requests" do
      with_http_server(working_directory: working_directory) do |server|
        invalid_body = JSON.generate(jsonrpc: "2.0", id: 1, method: "tools/call",
                                     params: { name: "nope" })
        codes = Array.new(100) do
          JSON.parse(post(server, invalid_body).body).dig("error", "code")
        end
        valid = post(server, tools_list(102))

        expect(codes.uniq).to eq([-32_602])
        expect(JSON.parse(valid.body).dig("result", "tools")).not_to be_empty
      end
    end
  end
end
