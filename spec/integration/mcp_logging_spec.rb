# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "json"
require "net/http"
require "timeout"
require "uri"

RSpec.describe "MCP logging" do
  let(:sentinel) { "SENTINEL_SOURCE_TOKEN_12345" }
  let(:files) do
    {
      "lib/example.rb" => "module Example\n  TOKEN = \"#{sentinel}\"\nend\n",
      ".package_metrics.yml" => "mystery: true\n"
    }
  end

  def post(server, body)
    uri = URI(server.endpoint)
    Net::HTTP.start(uri.host, uri.port) do |http|
      request = Net::HTTP::Post.new(
        uri.request_uri,
        "Content-Type" => "application/json",
        "Accept" => "application/json, text/event-stream"
      )
      request.body = body
      http.request(request)
    end
  end

  def tool_call(paths, id: 1)
    JSON.generate(jsonrpc: "2.0", id: id, method: "tools/call",
                  params: { name: "analyze_project", arguments: { paths: paths } })
  end

  it "logs the HTTP endpoint and one outcome line per call without source contents" do
    with_temporary_project(files) do |directory|
      with_http_server(working_directory: directory) do |server|
        post(server, tool_call(["lib"]))
        post(server, tool_call(["missing.rb"], id: 2))
        logs = server.stderr

        expect(logs).to include("MCP server listening on #{server.endpoint}")
        expect(logs).to include("tool=analyze_project outcome=ok")
        expect(logs).to include("tool=analyze_project outcome=error code=invalid_path")
        expect(logs).not_to include(sentinel)
        expect(server.stdout).to be_empty
      end
    end
  end

  it "writes stdio diagnostics to stderr and keeps stdout protocol-only" do
    with_temporary_project(files) do |directory|
      stdin, stdout, stderr, wait = spawn_stdio(working_directory: directory)
      stdin.puts(JSON.generate(jsonrpc: "2.0", id: 1, method: "initialize",
                               params: { protocolVersion: "2025-11-25", capabilities: {},
                                         clientInfo: { name: "spec", version: "1" } }))
      stdin.puts(tool_call(["lib"], id: 2))
      stdin.flush
      frames = Array.new(2) { Timeout.timeout(10) { stdout.gets } }

      stdin.close
      wait.value
      logs = stderr.read

      frames.each { |frame| expect(JSON.parse(frame)).to be_a(Hash) }
      expect(logs).to include("tool=analyze_project outcome=ok")
      expect(logs).not_to include(sentinel)
    end
  end
end
