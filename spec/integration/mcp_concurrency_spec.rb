# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "json"
require "net/http"
require "timeout"
require "uri"

RSpec.describe "MCP concurrency" do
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

  def analyze_request(id)
    JSON.generate(
      jsonrpc: "2.0", id: id, method: "tools/call",
      params: { name: "analyze_project",
                arguments: { paths: ["lib"], grouping: "file" } }
    )
  end

  def generated_files
    (1..60).to_h do |index|
      ["lib/generated/package_#{index}.rb", "module Package#{index}\nend\n"]
    end
  end

  it "completes 20 concurrent analyses with uncontaminated results" do
    with_temporary_project(generated_files) do |directory|
      with_http_server(working_directory: directory) do |server|
        payloads = Array.new(20) do |index|
          Thread.new do
            Timeout.timeout(60) do
              JSON.parse(post(server, analyze_request(index)).body)
                  .dig("result", "structuredContent")
            end
          end
        end.map(&:value)

        expect(payloads.map { |payload| payload.dig("overview", "package_count") }.uniq)
          .to eq([61])
        expect(payloads.map { |payload| payload["ranking"] }.uniq.length).to eq(1)
      end
    end
  end
end
