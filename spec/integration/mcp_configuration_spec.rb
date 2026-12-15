# frozen_string_literal: true

require "spec_helper"
require "package_metrics/mcp"
require "json"
require "open3"
require "rbconfig"

RSpec.describe "MCP configuration parity" do
  let(:config) do
    <<~YAML
      paths:
        - lib
      grouping: file
      exclude:
        - "**/ignored/**"
      thresholds:
        distance: 0.6
        afferent: 0
        efferent: 0
      fail_above_distance: 0.6
      mystery: true
    YAML
  end
  let(:files) do
    {
      "lib/alpha.rb" => "class Alpha\nend\n",
      "lib/beta.rb" => "class Beta\nend\n",
      "lib/ignored/skip.rb" => "class Skip\nend\n",
      ".package_metrics.yml" => config
    }
  end

  def result_of(response)
    response.fetch("result") { raise "missing result in #{response.inspect}" }
  end

  def cli_payload(directory)
    stdout, _stderr, status = Open3.capture3(
      RbConfig.ruby, File.join(McpServerHelpers::ROOT, "bin/package-metrics"),
      "analyze", "lib", "--format", "json", "--output", "-", chdir: directory
    )
    [JSON.parse(stdout), status]
  end

  def structured_analysis(client)
    result_of(
      client.call_tool(name: "analyze_project", arguments: { paths: ["lib"] })
    )["structuredContent"]
  end

  def assert_configuration(client, directory)
    structured = structured_analysis(client)
    expected, status = cli_payload(directory)
    # The CLI drops a file-only gate from the payload and exits only on the
    # --fail-above-distance flag; the MCP result reports the file gate as data.
    expect(expected.dig("analysis", "fail_above_distance")).to be_nil
    expected["analysis"]["fail_above_distance"] = 0.6

    expect(structured.except("mcp")).to eq(expected)
    assert_effective_settings(structured)
    assert_warnings_and_gate(structured)
    expect(status.exitstatus).to eq(0)
  end

  def assert_effective_settings(structured)
    expect(structured.dig("analysis", "grouping")).to eq("file")
    expect(structured.dig("analysis", "thresholds"))
      .to eq("distance" => 0.6, "afferent" => 0, "efferent" => 0)
    expect(structured.dig("analysis", "fail_above_distance")).to eq(0.6)
  end

  def assert_warnings_and_gate(structured)
    expect(structured.dig("mcp", "warnings"))
      .to eq(["unknown configuration key: mystery"])
    expect(structured.dig("mcp", "gate")).to include(
      "configured" => true, "threshold" => 0.6, "violated" => true,
      "packages_above_distance" => %w[lib/alpha.rb lib/beta.rb]
    )
  end

  it "matches the CLI over HTTP" do
    with_temporary_project(files) do |directory|
      with_http_server(working_directory: directory) do |server|
        client = http_client(server.endpoint)
        client.connect
        assert_configuration(client, directory)
      end
    end
  end

  it "matches the CLI over stdio" do
    with_temporary_project(files) do |directory|
      client = stdio_client(working_directory: directory)
      begin
        client.connect
        assert_configuration(client, directory)
      ensure
        client.transport.close
      end
    end
  end

  it "keeps the server alive after an invalid configuration file" do
    with_temporary_project(
      "lib/example.rb" => "module Example\nend\n",
      "broken.yml" => "paths: [lib\n"
    ) do |directory|
      with_http_server(working_directory: directory) do |server|
        client = http_client(server.endpoint)
        client.connect
        invalid = result_of(
          client.call_tool(name: "analyze_project",
                           arguments: { paths: ["lib"], config: "broken.yml" })
        )
        followed = result_of(
          client.call_tool(name: "analyze_project", arguments: { paths: ["lib"] })
        )

        expect(invalid["isError"]).to be(true)
        expect(invalid.dig("structuredContent", "error", "code")).to eq("invalid_request")
        expect(followed["isError"]).to be(false)
      end
    end
  end

  it "succeeds with zero packages when exclusions remove every Ruby file" do
    with_temporary_project(
      "lib/example.rb" => "module Example\nend\n",
      ".package_metrics.yml" => "paths:\n  - lib\nexclude:\n  - \"**/*.rb\"\n"
    ) do |directory|
      with_http_server(working_directory: directory) do |server|
        client = http_client(server.endpoint)
        client.connect
        result = result_of(
          client.call_tool(name: "analyze_project", arguments: { paths: ["lib"] })
        )

        expect(result["isError"]).to be(false)
        expect(result.dig("structuredContent", "overview", "package_count")).to eq(0)
        expect(result["content"].first["text"]).to include("Packages: 0")
      end
    end
  end
end
