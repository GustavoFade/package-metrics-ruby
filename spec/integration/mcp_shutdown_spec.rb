# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "json"
require "net/http"
require "socket"
require "timeout"
require "uri"

RSpec.describe "MCP shutdown" do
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

  def tools_list
    JSON.generate(jsonrpc: "2.0", id: 1, method: "tools/list")
  end

  it "exits zero on SIGTERM and SIGINT with empty stdout" do
    %w[TERM INT].each do |signal|
      server = start_http_server
      Process.kill(signal, server.pid)
      status = server.wait

      expect(status.exitstatus).to eq(0)
      expect(server.stdout).to be_empty
      server.cleanup
    end
  end

  it "drains an in-flight export without leaving a partial artifact" do
    with_temporary_project(generated_files) do |directory|
      with_http_server(working_directory: directory) do |server|
        destination = File.join(directory, "report.html")
        request = Thread.new do
          post(server, export_request(destination))
        rescue StandardError
          nil
        end
        sleep 0.1
        Process.kill("TERM", server.pid)
        request.join
        status = server.wait

        expect(status.exitstatus).to eq(0)
        assert_complete_artifact(destination, directory) if File.exist?(destination)
      end
    end
  end

  it "abandons a disconnected response and stays available" do
    with_http_server do |server|
      socket = TCPSocket.new(server.host, server.port)
      socket.write("POST /mcp HTTP/1.1\r\nHost: #{server.host}\r\n" \
                   "Content-Type: application/json\r\nContent-Length: 2\r\n\r\n{}")
      socket.close

      expect(JSON.parse(post(server, tools_list).body).dig("result", "tools")).not_to be_empty
    end
  end

  it "exits zero on stdio end of input" do
    stdin, stdout, _stderr, wait = spawn_stdio

    stdin.close

    expect(wait.value.exitstatus).to eq(0)
    expect(stdout.read).to be_empty
  end

  def generated_files
    (1..400).to_h do |index|
      ["lib/generated/package_#{index}.rb", "module Package#{index}\nend\n"]
    end
  end

  def export_request(destination)
    JSON.generate(
      jsonrpc: "2.0", id: 2, method: "tools/call",
      params: { name: "export_report",
                arguments: { paths: ["lib"], format: "html", grouping: "file",
                             output: destination } }
    )
  end

  def assert_complete_artifact(destination, directory)
    configuration = PackageMetrics::Configuration.default.with_overrides(
      paths: ["lib"], grouping: :file
    )
    result = PackageMetrics.analyze(["lib"], root: directory, config: configuration)
    expected = PackageMetrics::Report::HtmlExporter.call(result)
    expect(File.read(destination)).to eq(expected)
  end
end
