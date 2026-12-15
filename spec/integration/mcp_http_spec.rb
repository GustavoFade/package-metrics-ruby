# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "json"
require "net/http"
require "uri"

RSpec.describe "MCP over HTTP" do
  let(:working_directory) { project_fixture("clean_layers").to_s }

  def result_of(response)
    response.fetch("result") { raise "missing result in #{response.inspect}" }
  end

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

  def rpc(method, id: 1, params: nil)
    request = { jsonrpc: "2.0", id: id, method: method }
    request[:params] = params if params
    JSON.generate(request)
  end

  it "discovers analyze_project and analyzes the project" do
    with_http_server(working_directory: working_directory) do |server|
      client = http_client(server.endpoint)
      client.connect
      result = result_of(
        client.call_tool(name: "analyze_project", arguments: { paths: ["lib"] })
      )

      expect(client.tools.map(&:name)).to include("analyze_project")
      expect(result["isError"]).to be(false)
      expect(result["content"].first["text"]).to include("Packages: 4")
    end
  end

  it "returns a payload that matches the CLI data source" do
    with_http_server(working_directory: working_directory) do |server|
      client = http_client(server.endpoint)
      client.connect
      result = result_of(
        client.call_tool(name: "analyze_project", arguments: { paths: ["lib"] })
      )
      structured = result["structuredContent"]
      expected = PackageMetrics::Report::Payload.call(
        PackageMetrics.analyze(["lib"], root: working_directory,
                                        config: PackageMetrics::Configuration.default)
      )

      expect(structured.except("mcp")).to eq(expected)
      expect(structured.dig("mcp", "gate", "configured")).to be(false)
    end
  end

  it "returns an invalid_path error result and keeps serving" do
    with_http_server(working_directory: working_directory) do |server|
      client = http_client(server.endpoint)
      client.connect
      result = result_of(
        client.call_tool(name: "analyze_project", arguments: { paths: ["missing.rb"] })
      )
      followed = result_of(client.call_tool(name: "analyze_project", arguments: { paths: ["lib"] }))

      expect(result["isError"]).to be(true)
      expect(result.dig("structuredContent", "error", "code")).to eq("invalid_path")
      expect(followed["isError"]).to be(false)
    end
  end

  it "answers protocol errors without terminating the server" do
    with_http_server(working_directory: working_directory) do |server|
      malformed = post(server, "{not json")
      unknown = post(server, rpc("tools/call", id: 2, params: { name: "nope" }))
      unsupported = post(server, rpc("tools/list", id: 3),
                         headers: { "MCP-Protocol-Version" => "1999-01-01" })
      followed = post(server, rpc("tools/list", id: 4))

      expect(malformed.code).to eq("400")
      expect(JSON.parse(malformed.body).dig("error", "code")).to eq(-32_700)
      expect(JSON.parse(unknown.body).dig("error", "code")).to eq(-32_602)
      expect(JSON.parse(unsupported.body).dig("error", "code")).to eq(-32_022)
      expect(JSON.parse(followed.body).dig("result", "tools").map { |tool| tool["name"] })
        .to include("analyze_project")
    end
  end
end
