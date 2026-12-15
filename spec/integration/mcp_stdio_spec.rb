# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "json"
require "timeout"

RSpec.describe "MCP over stdio" do
  let(:working_directory) { project_fixture("clean_layers").to_s }

  def result_of(response)
    response.fetch("result") { raise "missing result in #{response.inspect}" }
  end

  def write_frame(stdin, frame)
    stdin.puts(JSON.generate(frame))
    stdin.flush
  end

  def read_frame(stdout)
    Timeout.timeout(10) { JSON.parse(stdout.gets) }
  end

  it "discovers analyze_project and matches the CLI data source" do
    client = stdio_client(working_directory: working_directory)
    begin
      client.connect
      result = result_of(
        client.call_tool(name: "analyze_project", arguments: { paths: ["lib"] })
      )
      structured = result["structuredContent"]
      expected = PackageMetrics::Report::Payload.call(
        PackageMetrics.analyze(["lib"], root: working_directory,
                                        config: PackageMetrics::Configuration.default)
      )

      expect(client.tools.map(&:name)).to include("analyze_project")
      expect(structured.except("mcp")).to eq(expected)
      expect(result["content"].first["text"]).to include("Packages: 4")
    ensure
      client.transport.close
    end
  end

  it "returns an invalid_path error result and keeps serving" do
    client = stdio_client(working_directory: working_directory)
    begin
      client.connect
      invalid = result_of(
        client.call_tool(name: "analyze_project", arguments: { paths: ["missing.rb"] })
      )
      followed = result_of(
        client.call_tool(name: "analyze_project", arguments: { paths: ["lib"] })
      )

      expect(invalid["isError"]).to be(true)
      expect(invalid.dig("structuredContent", "error", "code")).to eq("invalid_path")
      expect(followed["isError"]).to be(false)
    ensure
      client.transport.close
    end
  end

  it "answers protocol errors on stdout without terminating the server" do
    stdin, stdout, stderr, wait = spawn_stdio(working_directory: working_directory)
    stdin.puts("{not json")
    stdin.flush
    malformed = read_frame(stdout)

    write_frame(stdin, { jsonrpc: "2.0", id: 2, method: "tools/call",
                         params: { name: "nope" } })
    unknown = read_frame(stdout)

    write_frame(stdin, { jsonrpc: "2.0", id: 3, method: "tools/list",
                         params: { _meta: {
                           "io.modelcontextprotocol/protocolVersion" => "1999-01-01",
                           "io.modelcontextprotocol/clientCapabilities" => {}
                         } } })
    unsupported = read_frame(stdout)

    write_frame(stdin, { jsonrpc: "2.0", id: 4, method: "tools/list" })
    followed = read_frame(stdout)

    expect(malformed.dig("error", "code")).to eq(-32_700)
    expect(unknown.dig("error", "code")).to eq(-32_602)
    expect(unsupported.dig("error", "code")).to eq(-32_022)
    expect(followed.dig("result", "tools").map { |tool| tool["name"] })
      .to include("analyze_project")

    stdin.close
    expect(wait.value.exitstatus).to eq(0)
    expect(stderr.read).not_to include("from ")
  ensure
    stdin&.close unless stdin&.closed?
  end

  it "exits zero on end of input with protocol-only stdout" do
    stdin, stdout, _stderr, wait = spawn_stdio(working_directory: working_directory)
    stdin.close

    expect(wait.value.exitstatus).to eq(0)
    expect(stdout.read).to be_empty
  end
end
